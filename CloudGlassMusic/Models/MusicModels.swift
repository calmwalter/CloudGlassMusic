import Foundation

// MARK: - Audio Quality
enum AudioQuality: String, CaseIterable, Identifiable, Codable {
    case standard = "standard"
    case higher = "higher"
    case exhigh = "exhigh"
    case lossless = "lossless"
    case hires = "hires"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .standard: return "标准音质"
        case .higher: return "较高音质"
        case .exhigh: return "极高音质"
        case .lossless: return "无损 FLAC"
        case .hires: return "Hi-Res"
        }
    }

    var badgeText: String {
        switch self {
        case .standard: return "STD"
        case .higher: return "HQ"
        case .exhigh: return "HQ+"
        case .lossless: return "无损"
        case .hires: return "Hi-Res"
        }
    }
}

// MARK: - Core Domain Models
struct Track: Identifiable, Hashable, Codable {
    let id: Int
    let name: String
    let artists: [Artist]
    let album: Album
    let durationMs: Int
    let isVIP: Bool

    var artistNames: String {
        let names = artists.map(\.name).filter { !$0.isEmpty }
        return names.isEmpty ? "未知艺人" : names.joined(separator: " / ")
    }

    var durationSeconds: TimeInterval {
        TimeInterval(durationMs) / 1000.0
    }

    func artworkURL(size: Int = 600) -> URL? {
        album.artworkURL(size: size)
    }
}

struct Artist: Identifiable, Hashable, Codable {
    let id: Int
    let name: String
    let avatarURLString: String?
}

struct Album: Identifiable, Hashable, Codable {
    let id: Int
    let name: String
    let picURLString: String?

    func artworkURL(size: Int = 600) -> URL? {
        guard var raw = picURLString, !raw.isEmpty else { return nil }
        if raw.hasPrefix("http://") {
            raw = raw.replacingOccurrences(of: "http://", with: "https://")
        }
        if raw.contains("?") {
            return URL(string: raw)
        }
        return URL(string: "\(raw)?param=\(size)y\(size)")
    }
}

struct Playlist: Identifiable, Hashable, Codable {
    let id: Int
    let name: String
    let description: String
    let coverURLString: String?
    let playCount: Int
    let trackCount: Int
    let creatorName: String

    func coverURL(size: Int = 600) -> URL? {
        guard var raw = coverURLString, !raw.isEmpty else { return nil }
        if raw.hasPrefix("http://") {
            raw = raw.replacingOccurrences(of: "http://", with: "https://")
        }
        if raw.contains("?") {
            return URL(string: raw)
        }
        return URL(string: "\(raw)?param=\(size)y\(size)")
    }

    var formattedPlayCount: String {
        if playCount >= 100_000_000 {
            return String(format: "%.1f亿", Double(playCount) / 100_000_000.0)
        } else if playCount >= 10_000 {
            return String(format: "%.1f万", Double(playCount) / 10_000.0)
        }
        return "\(playCount)"
    }
}

struct UserProfile: Codable, Equatable {
    let userId: Int
    let nickname: String
    let avatarUrl: String?
    let signature: String?
    let vipType: Int

    var isVIP: Bool { vipType > 0 }
}

struct LyricLine: Identifiable, Hashable {
    let id = UUID()
    let time: TimeInterval
    let text: String
    let translation: String?
}

enum RepeatMode: Int, CaseIterable {
    case off
    case all
    case one

    var symbolName: String {
        switch self {
        case .off: return "repeat"
        case .all: return "repeat"
        case .one: return "repeat.1"
        }
    }

    var next: RepeatMode {
        switch self {
        case .off: return .all
        case .all: return .one
        case .one: return .off
        }
    }
}

// MARK: - LRC Parser
enum LRCParser {
    static func parse(lrc: String, tlyric: String? = nil) -> [LyricLine] {
        let mainMap = parseLines(lrc)
        let transMap = tlyric.map(parseLines) ?? [:]

        return mainMap.keys.sorted().compactMap { timestamp in
            guard let text = mainMap[timestamp], !text.isEmpty else { return nil }
            let translation = transMap[timestamp]
            return LyricLine(time: timestamp, text: text, translation: translation)
        }
    }

    private static func parseLines(_ raw: String) -> [TimeInterval: String] {
        var result: [TimeInterval: String] = [:]
        let pattern = #"\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return result }

        for line in raw.components(separatedBy: .newlines) {
            let nsLine = line as NSString
            let matches = regex.matches(in: line, range: NSRange(location: 0, length: nsLine.length))
            guard !matches.isEmpty else { continue }

            let lastEnd = matches.last!.range.location + matches.last!.range.length
            let text = nsLine.substring(from: lastEnd).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }

            for match in matches {
                let minStr = nsLine.substring(with: match.range(at: 1))
                let secStr = nsLine.substring(with: match.range(at: 2))
                let msStr = match.range(at: 3).location != NSNotFound
                    ? nsLine.substring(with: match.range(at: 3))
                    : "0"

                let minutes = Double(minStr) ?? 0
                let seconds = Double(secStr) ?? 0
                let fraction: Double
                switch msStr.count {
                case 1: fraction = (Double(msStr) ?? 0) / 10.0
                case 2: fraction = (Double(msStr) ?? 0) / 100.0
                default: fraction = (Double(msStr) ?? 0) / 1000.0
                }
                let time = minutes * 60.0 + seconds + fraction
                result[time] = text
            }
        }
        return result
    }
}

// MARK: - Demo Catalog (Offline / Preview Fallback)
enum DemoCatalog {
    static let sampleTracks: [Track] = [
        Track(
            id: 186016,
            name: "晴天",
            artists: [Artist(id: 6452, name: "周杰伦", avatarURLString: nil)],
            album: Album(id: 18905, name: "叶惠美", picURLString: nil),
            durationMs: 269000,
            isVIP: true
        ),
        Track(
            id: 210049,
            name: "夜曲",
            artists: [Artist(id: 6452, name: "周杰伦", avatarURLString: nil)],
            album: Album(id: 21107, name: "十一月的萧邦", picURLString: nil),
            durationMs: 226000,
            isVIP: true
        ),
        Track(
            id: 1901371647,
            name: "孤勇者",
            artists: [Artist(id: 2116, name: "陈奕迅", avatarURLString: nil)],
            album: Album(id: 137142551, name: "孤勇者", picURLString: nil),
            durationMs: 256000,
            isVIP: false
        ),
        Track(
            id: 1407551413,
            name: "Mojito",
            artists: [Artist(id: 6452, name: "周杰伦", avatarURLString: nil)],
            album: Album(id: 90743831, name: "Mojito", picURLString: nil),
            durationMs: 185000,
            isVIP: false
        )
    ]

    static let samplePlaylists: [Playlist] = [
        Playlist(
            id: 3778678,
            name: "云音乐热歌榜",
            description: "云音乐用户一周内收听所有线上歌曲官方 TOP 排行榜，每周四更新。",
            coverURLString: nil,
            playCount: 6_280_000_000,
            trackCount: 200,
            creatorName: "网易云音乐"
        ),
        Playlist(
            id: 19723756,
            name: "云音乐飙升榜",
            description: "云音乐中每天热度上升最快的 100 首单曲，每日更新。",
            coverURLString: nil,
            playCount: 4_120_000_000,
            trackCount: 100,
            creatorName: "网易云音乐"
        ),
        Playlist(
            id: 3779629,
            name: "云音乐新歌榜",
            description: "云音乐用户一周内收听所有新歌官方 TOP 排行榜，每日更新。",
            coverURLString: nil,
            playCount: 3_450_000_000,
            trackCount: 100,
            creatorName: "网易云音乐"
        )
    ]
}
