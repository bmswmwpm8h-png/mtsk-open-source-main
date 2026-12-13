//
//  ReadingSessionTracker.swift
//  mtsk
//
//  阅读统计 PR2：把阅读/听书会话的「启停」换算成秒数写进 ReadingStatsRepositoryProtocol。
//  调用方只管 begin/resume/pause/end 四个动作，不用关心计时细节：
//  - begin：打开一本书开始计时，返回一个 Handle。
//  - resume/pause：翻到前台/切到后台、播放/暂停，反复调用成本很低。
//  - end：彻底结束这次阅读（离开阅读器、换书、播放器 leave）。
//  内部每 `tickInterval` 秒自动给所有「正在跑」的会话补一次心跳并落库，调用方不用自己维护定时器；
//  没有会话在跑时计时器自动停，不会在后台空转耗电。
//

import Foundation

@MainActor
final class ReadingSessionTracker {
    static let shared = ReadingSessionTracker()

    struct Handle: Hashable {
        fileprivate let id = UUID()
    }

    private struct Session {
        let bookID: String
        let bookTitle: String
        let mediaType: ReadingMediaType
        var lastTickAt: Date
        var isRunning: Bool
    }

    private var repository: (any ReadingStatsRepositoryProtocol)?
    private var sessions: [UUID: Session] = [:]
    private var timer: Timer?

    private let nowProvider: () -> Date
    private let idleThreshold: TimeInterval
    private let tickInterval: TimeInterval
    private let calendar: Calendar

    /// 生产代码用 `.shared` + `configure(repository:)`；测试传自己的参数直接 new 一个，
    /// 不用等真的 Timer——用 `flushAllRunning()` 手动触发一次心跳即可。
    init(
        nowProvider: @escaping () -> Date = Date.init,
        idleThreshold: TimeInterval = ReadingSessionTiming.defaultIdleThreshold,
        tickInterval: TimeInterval = 20,
        calendar: Calendar = .current
    ) {
        self.nowProvider = nowProvider
        self.idleThreshold = idleThreshold
        self.tickInterval = tickInterval
        self.calendar = calendar
    }

    func configure(repository: any ReadingStatsRepositoryProtocol) {
        self.repository = repository
    }

    @discardableResult
    func begin(bookID: String, bookTitle: String, mediaType: ReadingMediaType) -> Handle {
        let handle = Handle()
        sessions[handle.id] = Session(
            bookID: bookID, bookTitle: bookTitle, mediaType: mediaType,
            lastTickAt: nowProvider(), isRunning: true
        )
        startTimerIfNeeded()
        return handle
    }

    /// 从暂停/切后台恢复：从这一刻起重新计时，暂停期间的时间不会被追加。
    func resume(_ handle: Handle) {
        guard var session = sessions[handle.id], !session.isRunning else { return }
        session.isRunning = true
        session.lastTickAt = nowProvider()
        sessions[handle.id] = session
        startTimerIfNeeded()
    }

    /// 切后台/暂停：先把已经攒的时间落库，再停止计时，直到下次 resume。
    func pause(_ handle: Handle) async {
        guard var session = sessions[handle.id], session.isRunning else { return }
        let now = nowProvider()
        session.isRunning = false
        sessions[handle.id] = session
        stopTimerIfIdle()
        await persist(session, until: now)
    }

    /// 彻底结束这次阅读：落库剩余时间并移除会话。
    func end(_ handle: Handle) async {
        guard let session = sessions.removeValue(forKey: handle.id) else { return }
        stopTimerIfIdle()
        if session.isRunning { await persist(session, until: nowProvider()) }
    }

    /// 定时器回调，以及测试里替代真实定时器手动触发的入口：给所有「正在跑」的会话补一次心跳。
    func flushAllRunning() async {
        for id in sessions.keys {
            guard let session = sessions[id], session.isRunning else { continue }
            let now = nowProvider()
            sessions[id]?.lastTickAt = now
            await persist(session, until: now)
        }
    }

    private func persist(_ session: Session, until now: Date) async {
        let seconds = ReadingSessionTiming.activeSeconds(from: session.lastTickAt, to: now, idleThreshold: idleThreshold)
        guard seconds > 0, let repository else { return }
        let dayKey = ReadingSessionTiming.dayKey(for: now, calendar: calendar)
        try? await repository.addSeconds(
            seconds, bookID: session.bookID, bookTitle: session.bookTitle,
            mediaType: session.mediaType, dayKey: dayKey
        )
    }

    private func startTimerIfNeeded() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: tickInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.flushAllRunning() }
        }
        if let timer { RunLoop.main.add(timer, forMode: .common) }
    }

    private func stopTimerIfIdle() {
        guard sessions.values.allSatisfy({ !$0.isRunning }) else { return }
        timer?.invalidate()
        timer = nil
    }
}
