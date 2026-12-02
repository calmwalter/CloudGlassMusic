import Foundation

// MARK: - API Errors
enum NetEaseAPIError: LocalizedError {
    case invalidBaseURL
    case networkError(Error)
    case invalidResponse
    case serverError(code: Int, message: String)
    case emptyAudioURL

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "网易云 API 服务器地址无效，请在设置中检查。"
        case .networkError(let error):
            return "网络请求失败：\(error.localizedDescription)"
        case .invalidResponse:
            return "服务器返回格式无法解析。"
        case .serverError(let code, let message):
            return "接口错误 (\(code))：\(message)"
        case .emptyAudioURL:
            return "该曲目暂无可用播放链接（可能需要网易云黑胶 VIP 或版权受限）。"
        }
    }
}

// MARK: - QR Login Types
struct QRLoginKeyResponse {
    let unikey: String
    let qrURL: String
}

enum QRCheckStatus: Equatable {
    case expired
    case waitingForScan
    case waitingConfirmation(nickname: String?, avatarURL: String?)
    case authorized(cookie: String)
    case unknown(Int)
}

// MARK: - NetEase Cloud Music API Client
/// Connects to any NeteaseCloudMusicApi / NeteaseCloudMusicApiEnhanced / ncm-api-rs compatible service.
@MainActor
final class NetEaseAPIClient {
    static let defaultBaseURL = "http://localhost:3000"
    private static let baseURLStorageKey = "netease_api_base_url"
    private static let cookieKeychainKey = "netease_session_cookie"

    var baseURLString: String {
        didSet {
            UserDefaults.standard.set(baseURLString, forKey: Self.baseURLStorageKey)
        }
    }

    var cookie: String? {
        didSet {
            if let cookie, !cookie.isEmpty {
                KeychainStore.save(cookie, forKey: Self.cookieKeychainKey)
            } else {
                KeychainStore.delete(forKey: Self.cookieKeychainKey)
            }
        }
    }

    private let session: URLSession

    init() {
        self.baseURLString = UserDefaults.standard.string(forKey: Self.baseURLStorageKey) ?? Self.defaultBaseURL
        self.cookie = KeychainStore.load(forKey: Self.cookieKeychainKey)

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        self.session = URLSession(configuration: config)
    }

    // MARK: - Core Request
    private func requestJSON(
        path: String,
        queryItems: [URLQueryItem] = [],
        includeCookie: Bool = true,
        addTimestamp: Bool = false
    ) async throws -> [String: Any] {
        let trimmedBase = baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard var components = URLComponents(string: "\(trimmedBase)\(path)") else {
            throw NetEaseAPIError.invalidBaseURL
        }

        var items = queryItems
        if addTimestamp {
            items.append(URLQueryItem(name: "timestamp", value: "\(Int(Date().timeIntervalSince1970 * 1000))"))
        }
        if includeCookie, let cookie, !cookie.isEmpty {
            items.append(URLQueryItem(name: "cookie", value: cookie))
        }
        if !items.isEmpty {
            components.queryItems = items
        }

        guard let url = components.url else {
            throw NetEaseAPIError.invalidBaseURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw NetEaseAPIError.invalidResponse
            }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw NetEaseAPIError.invalidResponse
            }
            if http.statusCode >= 400 {
                let msg = (json["message"] as? String) ?? (json["msg"] as? String) ?? "HTTP \(http.statusCode)"
                throw NetEaseAPIError.serverError(code: http.statusCode, message: msg)
            }
            return json
        } catch let error as NetEaseAPIError {
            throw error
        } catch {
            throw NetEaseAPIError.networkError(error)
        }
    }

    // MARK: - Authentication
    func createQRLoginSession() async throws -> QRLoginKeyResponse {
        let keyJSON = try await requestJSON(path: "/login/qr/key", includeCookie: false, addTimestamp: true)
        guard
            let data = keyJSON["data"] as? [String: Any],
            let unikey = data["unikey"] as? String, !unikey.isEmpty
        else {
            throw NetEaseAPIError.invalidResponse
        }

        let createJSON = try await requestJSON(
            path: "/login/qr/create",
            queryItems: [URLQueryItem(name: "key", value: unikey)],
            includeCookie: false,
            addTimestamp: true
        )
        guard
            let createData = createJSON["data"] as? [String: Any],
            let qrURL = createData["qrurl"] as? String, !qrURL.isEmpty
        else {
            throw NetEaseAPIError.invalidResponse
        }

        return QRLoginKeyResponse(unikey: unikey, qrURL: qrURL)
    }

    func checkQRStatus(key: String) async throws -> QRCheckStatus {
        let json = try await requestJSON(
            path: "/login/qr/check",
            queryItems: [URLQueryItem(name: "key", value: key)],
            includeCookie: false,
            addTimestamp: true
        )
        let code = (json["code"] as? Int) ?? -1
        switch code {
        case 800:
            return .expired
        case 801:
            return .waitingForScan
        case 802:
            let nickname = json["nickname"] as? String
            let avatar = json["avatarUrl"] as? String
            return .waitingConfirmation(nickname: nickname, avatarURL: avatar)
        case 803:
            let cookie = (json["cookie"] as? String) ?? ""
            return .authorized(cookie: cookie)
        default:
            return .unknown(code)
        }
    }

    func registerAnonymous() async throws -> String {
        let json = try await requestJSON(path: "/register/anonimous", includeCookie: false, addTimestamp: true)
        guard let cookie = json["cookie"] as? String, !cookie.isEmpty else {
            throw NetEaseAPIError.invalidResponse
        }
        return cookie
    }

    func fetchLoginStatus() async throws -> UserProfile? {
        let json = try await requestJSON(path: "/login/status", addTimestamp: true)
        let data = (json["data"] as? [String: Any]) ?? json
        guard let profile = data["profile"] as? [String: Any],
              let userId = profile["userId"] as? Int,
              let nickname = profile["nickname"] as? String else {
            return nil
        }
        return UserProfile(
            userId: userId,
            nickname: nickname,
            avatarUrl: profile["avatarUrl"] as? String,
            signature: profile["signature"] as? String,
            vipType: (profile["vipType"] as? Int) ?? 0
        )
    }

    // MARK: - Home & Discovery
    func fetchPersonalizedPlaylists(limit: Int = 12) async throws -> [Playlist] {
        let json = try await requestJSON(
            path: "/personalized",
            queryItems: [URLQueryItem(name: "limit", value: "\(limit)")]
        )
        let rawList = (json["result"] as? [[String: Any]]) ?? []
        return rawList.compactMap(parsePlaylist)
    }

    func fetchDailyRecommendSongs() async throws -> [Track] {
        let json = try await requestJSON(path: "/recommend/songs")
        let data = json["data"] as? [String: Any]
        let rawSongs = (data?["dailySongs"] as? [[String: Any]]) ?? []
        return rawSongs.compactMap { parseTrack($0) }
    }

    func fetchTopLists() async throws -> [Playlist] {
        let json = try await requestJSON(path: "/toplist")
        let rawList = (json["list"] as? [[String: Any]]) ?? []
        return rawList.compactMap(parsePlaylist)
    }

    func fetchNewSongs(limit: Int = 15) async throws -> [Track] {
        let json = try await requestJSON(
            path: "/personalized/newsong",
            queryItems: [URLQueryItem(name: "limit", value: "\(limit)")]
        )
        let rawList = (json["result"] as? [[String: Any]]) ?? []
        return rawList.compactMap { item -> Track? in
            if let song = item["song"] as? [String: Any] {
                return parseTrack(song, fallbackPic: item["picUrl"] as? String)
            }
            return parseTrack(item)
        }
    }

    // MARK: - User Library
    func fetchUserPlaylists(uid: Int) async throws -> [Playlist] {
        let json = try await requestJSON(
            path: "/user/playlist",
            queryItems: [URLQueryItem(name: "uid", value: "\(uid)")]
        )
        let rawList = (json["playlist"] as? [[String: Any]]) ?? []
        return rawList.compactMap(parsePlaylist)
    }

    func fetchPlaylistTracks(playlistId: Int, limit: Int = 100) async throws -> [Track] {
        let json = try await requestJSON(
            path: "/playlist/track/all",
            queryItems: [
                URLQueryItem(name: "id", value: "\(playlistId)"),
                URLQueryItem(name: "limit", value: "\(limit)")
            ]
        )
        let rawSongs = (json["songs"] as? [[String: Any]]) ?? []
        return rawSongs.compactMap { parseTrack($0) }
    }

    func fetchLikedTrackIDs(uid: Int) async throws -> Set<Int> {
        let json = try await requestJSON(
            path: "/likelist",
            queryItems: [URLQueryItem(name: "uid", value: "\(uid)")],
            addTimestamp: true
        )
        let ids = (json["ids"] as? [Int]) ?? []
        return Set(ids)
    }

    func toggleLikeTrack(trackId: Int, like: Bool) async throws {
        _ = try await requestJSON(
            path: "/like",
            queryItems: [
                URLQueryItem(name: "id", value: "\(trackId)"),
                URLQueryItem(name: "like", value: like ? "true" : "false")
            ],
            addTimestamp: true
        )
    }

    // MARK: - Search
    func searchTracks(keywords: String, limit: Int = 30) async throws -> [Track] {
        let json = try await requestJSON(
            path: "/cloudsearch",
            queryItems: [
                URLQueryItem(name: "keywords", value: keywords),
                URLQueryItem(name: "type", value: "1"),
                URLQueryItem(name: "limit", value: "\(limit)")
            ]
        )
        let result = json["result"] as? [String: Any]
        let rawSongs = (result?["songs"] as? [[String: Any]]) ?? []
        return rawSongs.compactMap { parseTrack($0) }
    }

    func searchPlaylists(keywords: String, limit: Int = 20) async throws -> [Playlist] {
        let json = try await requestJSON(
            path: "/cloudsearch",
            queryItems: [
                URLQueryItem(name: "keywords", value: keywords),
                URLQueryItem(name: "type", value: "1000"),
                URLQueryItem(name: "limit", value: "\(limit)")
            ]
        )
        let result = json["result"] as? [String: Any]
        let rawPlaylists = (result?["playlists"] as? [[String: Any]]) ?? []
        return rawPlaylists.compactMap(parsePlaylist)
    }

    func fetchHotSearchKeywords() async throws -> [String] {
        let json = try await requestJSON(path: "/search/hot/detail")
        let list = (json["data"] as? [[String: Any]]) ?? []
        return list.compactMap { $0["searchWord"] as? String }
    }

    // MARK: - Playback URL & Lyrics
    func fetchSongURL(trackId: Int, quality: AudioQuality = .exhigh) async throws -> URL {
        let json = try await requestJSON(
            path: "/song/url/v1",
            queryItems: [
                URLQueryItem(name: "id", value: "\(trackId)"),
                URLQueryItem(name: "level", value: quality.rawValue)
            ]
        )
        guard
            let dataList = json["data"] as? [[String: Any]],
            let first = dataList.first,
            var rawURL = first["url"] as? String,
            !rawURL.isEmpty
        else {
            throw NetEaseAPIError.emptyAudioURL
        }
        if rawURL.hasPrefix("http://") {
            rawURL = rawURL.replacingOccurrences(of: "http://", with: "https://")
        }
        guard let url = URL(string: rawURL) else {
            throw NetEaseAPIError.emptyAudioURL
        }
        return url
    }

    func fetchLyrics(trackId: Int) async throws -> [LyricLine] {
        let json = try await requestJSON(
            path: "/lyric",
            queryItems: [URLQueryItem(name: "id", value: "\(trackId)")]
        )
        let lrc = (json["lrc"] as? [String: Any])?["lyric"] as? String ?? ""
        let tlyric = (json["tlyric"] as? [String: Any])?["lyric"] as? String
        return LRCParser.parse(lrc: lrc, tlyric: tlyric)
    }

    // MARK: - JSON Parsers
    private func parseTrack(_ dict: [String: Any], fallbackPic: String? = nil) -> Track? {
        guard let id = dict["id"] as? Int, let name = dict["name"] as? String else {
            return nil
        }

        let rawArtists = (dict["ar"] as? [[String: Any]]) ?? (dict["artists"] as? [[String: Any]]) ?? []
        let artists: [Artist] = rawArtists.compactMap { a in
            guard let aName = a["name"] as? String else { return nil }
            return Artist(
                id: (a["id"] as? Int) ?? 0,
                name: aName,
                avatarURLString: a["picUrl"] as? String
            )
        }

        let rawAlbum = (dict["al"] as? [String: Any]) ?? (dict["album"] as? [String: Any]) ?? [:]
        let album = Album(
            id: (rawAlbum["id"] as? Int) ?? 0,
            name: (rawAlbum["name"] as? String) ?? "",
            picURLString: (rawAlbum["picUrl"] as? String) ?? fallbackPic
        )

        let duration = (dict["dt"] as? Int) ?? (dict["duration"] as? Int) ?? 0
        let fee = (dict["fee"] as? Int) ?? 0

        return Track(
            id: id,
            name: name,
            artists: artists,
            album: album,
            durationMs: duration,
            isVIP: fee == 1
        )
    }

    private func parsePlaylist(_ dict: [String: Any]) -> Playlist? {
        guard let id = dict["id"] as? Int, let name = dict["name"] as? String else {
            return nil
        }
        let creator = dict["creator"] as? [String: Any]
        return Playlist(
            id: id,
            name: name,
            description: (dict["description"] as? String) ?? (dict["copywriter"] as? String) ?? "",
            coverURLString: (dict["coverImgUrl"] as? String) ?? (dict["picUrl"] as? String),
            playCount: (dict["playCount"] as? Int) ?? 0,
            trackCount: (dict["trackCount"] as? Int) ?? 0,
            creatorName: (creator?["nickname"] as? String) ?? "网易云音乐"
        )
    }
}
