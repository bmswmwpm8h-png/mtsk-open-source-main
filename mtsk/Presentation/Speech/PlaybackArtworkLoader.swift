import UIKit

typealias PlaybackArtworkLoader = @MainActor (_ sourceID: String, _ coverURL: String?, _ localPath: String?) async -> UIImage?

extension RemoteCoverPipeline {
    @MainActor
    static func playbackArtworkLoader(
        sourceRepository: any SourceRepositoryProtocol,
        coverStore: CoverStore,
        legadoImageDecoder: LegadoImageDecoder
    ) -> PlaybackArtworkLoader {
        { sourceID, coverURL, localPath in
            let size = CGSize(width: 384, height: 384)
            let coverURL = coverURL?.trimmingCharacters(in: .whitespacesAndNewlines)
            let fileURL = coverURL.flatMap(URL.init(string:))
            let filePath = fileURL.flatMap { $0.isFileURL ? $0.path : nil }
            for candidate in [localPath, filePath] {
                guard !Task.isCancelled else { return nil }
                if let path = candidate?.trimmingCharacters(in: .whitespacesAndNewlines), !path.isEmpty,
                   let image = await DisplayImageDecoder.shared.image(
                       contentsOfFile: path, identity: sourceID, size: size, scale: 1, sizing: .fit, rejectsPlaceholder: true
                   ) {
                    return image
                }
            }
            guard !Task.isCancelled, let coverURL, !coverURL.isEmpty, fileURL?.isFileURL != true,
                  let payload = await resolveCoverPayload(
                      sourceID: sourceID, rawCoverURL: coverURL, sourceRepository: sourceRepository,
                      coverStore: coverStore, legadoImageDecoder: legadoImageDecoder
                  ) else { return nil }
            switch payload {
            case .data(let data, let salt):
                return await DisplayImageDecoder.shared.image(
                    data: data, identity: sourceID + "|" + (salt ?? ""), size: size, scale: 1, sizing: .fit, rejectsPlaceholder: true
                )
            case .cachedFile(let path, let salt):
                return await DisplayImageDecoder.shared.image(
                    contentsOfFile: path, identity: sourceID + "|" + (salt ?? ""), size: size, scale: 1, sizing: .fit, rejectsPlaceholder: true
                )
            }
        }
    }
}
