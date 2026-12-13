import Foundation

public struct ReaderDialogueHighlightSettings: Codable, Hashable, Sendable {
    enum Mode: String, Codable, Sendable {
        case solid, alternating, mixed, gradient
    }

    public static let defaultColorHex = "B63730"
    static let defaultColors = [defaultColorHex, "167D78", "8059A9"]
    private static let suggestedColors = defaultColors + ["266BC0", "A45E1E", "B44E78"]

    var enabled: Bool
    var mode: Mode
    var includesQuotationMarks: Bool
    private(set) var colors: [String]
    var colorHex: String { colors[0] }

    public init(enabled: Bool = false) {
        self.init(enabled: enabled, mode: .alternating, colors: Self.defaultColors)
    }

    public init(enabled: Bool = false, colorHex: String) {
        self.init(enabled: enabled, mode: .solid, colors: [colorHex])
    }

    init(enabled: Bool, mode: Mode, colors: [String], includesQuotationMarks: Bool = false) {
        self.enabled = enabled
        self.mode = mode
        self.includesQuotationMarks = includesQuotationMarks
        let valid = colors.compactMap(Self.normalized)
        // A single-color book can switch to any multicolor mode immediately.
        self.colors = valid.count >= 2 ? valid : valid + Self.defaultColors.filter { !valid.contains($0) }
    }

    mutating func setColor(_ hex: String, at index: Int) {
        guard colors.indices.contains(index), let value = Self.normalized(hex) else { return }
        colors[index] = value
    }

    mutating func addColor() {
        let suggested = Self.suggestedColors
        colors.append(suggested.first { !colors.contains($0) } ?? suggested[colors.count % suggested.count])
    }

    mutating func removeColor(at index: Int) {
        guard colors.count > 2, colors.indices.contains(index) else { return }
        colors.remove(at: index)
    }

    private static func normalized(_ colorHex: String) -> String? {
        let value = colorHex.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = value.hasPrefix("#") ? value.dropFirst() : value[...]
        guard digits.count == 6, digits.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
        return digits.uppercased()
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let enabled = try values.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
        let previousColor = try? values.decode(String.self, forKey: .colorHex)
        let rotated = try? values.decode(Bool.self, forKey: .rotateColors)
        let previousMode: Mode = (values.contains(.colorHex) || rotated == false) ? .solid : .alternating
        let mode = (try? values.decode(Mode.self, forKey: .mode)) ?? previousMode
        let palette = (try? values.decode([String].self, forKey: .colors)) ?? [previousColor].compactMap { $0 }
        let includesQuotationMarks = (try? values.decode(Bool.self, forKey: .includesQuotationMarks)) ?? false
        self.init(enabled: enabled, mode: mode, colors: palette, includesQuotationMarks: includesQuotationMarks)
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(enabled, forKey: .enabled)
        try values.encode(mode, forKey: .mode)
        try values.encode(colors, forKey: .colors)
        try values.encode(colorHex, forKey: .colorHex)
        try values.encode(includesQuotationMarks, forKey: .includesQuotationMarks)
    }

    private enum CodingKeys: String, CodingKey {
        case enabled, mode, colors, colorHex, rotateColors, includesQuotationMarks
    }
}

enum ReaderDialogueHighlighter {
    private static let delimiters = CharacterSet(charactersIn: "“”「」『』")

    /// The returned UTF-16 ranges contain the text inside completed pairs.
    static func ranges(in text: String) -> [NSRange] {
        dialogues(in: text).flatMap { $0 }
    }

    /// A completed outer quote is one dialogue, even when inner quotes split its text into runs.
    static func dialogues(in text: String, includesQuotationMarks: Bool = false) -> [[NSRange]] {
        var openings: [(offset: Int, closing: UInt16)] = []
        var matched: [Range<Int>] = []
        for (offset, unit) in text.utf16.enumerated() {
            switch unit {
            case 0x201C: // “
                openings.append((offset, 0x201D))
            case 0x300C: // 「
                openings.append((offset, 0x300D))
            case 0x300E: // 『
                openings.append((offset, 0x300F))
            case 0x201D, 0x300D, 0x300F: // ” 」 』
                guard let matchIndex = openings.lastIndex(where: { $0.closing == unit }) else { continue }
                let opening = openings[matchIndex].offset
                openings.removeSubrange(matchIndex...)
                guard opening + 1 < offset else { continue }
                // A completed outer pair already covers its completed inner pairs.
                while let last = matched.last, last.lowerBound > opening {
                    matched.removeLast()
                }
                matched.append((opening + 1)..<offset)
            default:
                break
            }
        }

        let source = text as NSString
        return matched.compactMap { match in
            var ranges: [NSRange] = []
            var start = match.lowerBound
            while start < match.upperBound {
                let remaining = NSRange(location: start, length: match.upperBound - start)
                let delimiter = source.rangeOfCharacter(from: delimiters, range: remaining)
                let end = delimiter.location == NSNotFound ? match.upperBound : delimiter.location
                if end > start {
                    ranges.append(NSRange(location: start, length: end - start))
                }
                start = end + 1
            }
            guard !ranges.isEmpty else { return nil }
            if includesQuotationMarks {
                return [NSRange(location: match.lowerBound - 1, length: match.count + 2)]
            }
            return ranges
        }
    }
}
