import CoreImage.CIFilterBuiltins
import Foundation
import Observation
import Photos
import SwiftUI
import UIKit

@MainActor
@Observable
final class AuthManager {
    enum QRState: Equatable {
        case idle
        case loading
        case ready(qrURL: String)
        case scanned(nickname: String?)
        case expired
        case authorized
        case error(String)
    }

    private let api: NetEaseAPIClient
    private var pollTask: Task<Void, Never>?
    private var activeUnikey: String?

    var user: UserProfile?
    var isGuest: Bool = false
    var likedTrackIDs: Set<Int> = []
    var qrState: QRState = .idle
    var qrImage: UIImage?
    var toastMessage: String?

    var isLoggedIn: Bool { user != nil }

    init(api: NetEaseAPIClient) {
        self.api = api
    }

    // MARK: - Bootstrap Session
    func restoreSessionIfPossible() async {
        if let cookie = api.cookie, !cookie.isEmpty {
            do {
                if let profile = try await api.fetchLoginStatus() {
                    self.user = profile
                    self.isGuest = false
                    self.likedTrackIDs = (try? await api.fetchLikedTrackIDs(uid: profile.userId)) ?? []
                    return
                }
            } catch {
                // Keep silent on launch if backend isn't running yet
            }
        }
        // Fallback to anonymous guest cookie when backend is reachable
        if api.cookie == nil {
            if let guestCookie = try? await api.registerAnonymous() {
                api.cookie = guestCookie
                isGuest = true
            }
        }
    }

    // MARK: - QR Login Flow
    func startQRLogin() {
        stopQRPolling()
        qrState = .loading
        qrImage = nil

        pollTask = Task {
            do {
                let session = try await api.createQRLoginSession()
                self.activeUnikey = session.unikey
                self.qrImage = Self.generateQRCode(from: session.qrURL)
                self.qrState = .ready(qrURL: session.qrURL)
                await pollQRStatus(key: session.unikey)
            } catch {
                self.qrState = .error(error.localizedDescription)
            }
        }
    }

    func stopQRPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    private func pollQRStatus(key: String) async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(2))
            if Task.isCancelled { break }

            do {
                let status = try await api.checkQRStatus(key: key)
                switch status {
                case .waitingForScan:
                    continue
                case .waitingConfirmation(let nickname, _):
                    qrState = .scanned(nickname: nickname)
                case .expired:
                    qrState = .expired
                    return
                case .authorized(let cookie):
                    api.cookie = cookie
                    isGuest = false
                    if let profile = try? await api.fetchLoginStatus() {
                        self.user = profile
                        self.likedTrackIDs = (try? await api.fetchLikedTrackIDs(uid: profile.userId)) ?? []
                    }
                    qrState = .authorized
                    return
                case .unknown:
                    continue
                }
            } catch {
                // Transient network error during poll: retry next tick
                continue
            }
        }
    }

    // MARK: - Save QR & Open NetEase Cloud Music App
    /// Because NetEase Cloud Music does not offer public OAuth2 redirect SDK for third-party iOS apps,
    /// the smoothest single-device authorization flow is saving the QR code to Photos and opening
    /// the official NetEase Cloud Music app via `orpheus://` to scan from album.
    func saveQRAndOpenNetEaseApp() async {
        guard let image = qrImage else { return }

        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        if status == .authorized || status == .limited {
            UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
            toastMessage = "二维码已存入相册，正在跳转网易云音乐..."
        } else {
            toastMessage = "未获得相册权限，正在直接打开网易云音乐..."
        }

        try? await Task.sleep(for: .milliseconds(450))
        if let url = URL(string: "orpheus://"), await UIApplication.shared.canOpenURL(url) {
            await UIApplication.shared.open(url)
        } else {
            toastMessage = "未检测到网易云音乐 App，请用另一台设备扫码或使用 Cookie 登录。"
        }
    }

    // MARK: - Direct Cookie Login
    func loginWithCookie(_ rawCookie: String) async throws {
        let trimmed = rawCookie.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        api.cookie = trimmed
        let profile = try await api.fetchLoginStatus()
        guard let profile else {
            api.cookie = nil
            throw NetEaseAPIError.serverError(code: 401, message: "Cookie 无效或已过期，请检查是否包含 MUSIC_U。")
        }
        self.user = profile
        self.isGuest = false
        self.likedTrackIDs = (try? await api.fetchLikedTrackIDs(uid: profile.userId)) ?? []
    }

    func continueAsGuest() async {
        stopQRPolling()
        if let guestCookie = try? await api.registerAnonymous() {
            api.cookie = guestCookie
        }
        self.user = nil
        self.isGuest = true
        self.likedTrackIDs = []
    }

    func logout() {
        stopQRPolling()
        api.cookie = nil
        user = nil
        isGuest = false
        likedTrackIDs = []
        qrState = .idle
    }

    // MARK: - Likes
    func isLiked(_ trackId: Int) -> Bool {
        likedTrackIDs.contains(trackId)
    }

    func toggleLike(_ track: Track) async {
        guard isLoggedIn else { return }
        let targetLike = !isLiked(track.id)
        if targetLike {
            likedTrackIDs.insert(track.id)
        } else {
            likedTrackIDs.remove(track.id)
        }
        do {
            try await api.toggleLikeTrack(trackId: track.id, like: targetLike)
        } catch {
            // Revert on failure
            if targetLike {
                likedTrackIDs.remove(track.id)
            } else {
                likedTrackIDs.insert(track.id)
            }
        }
    }

    // MARK: - QR Code Generator
    private static func generateQRCode(from string: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"

        guard let outputImage = filter.outputImage else { return nil }
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
