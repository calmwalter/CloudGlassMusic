import SwiftUI

struct LoginSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AuthManager.self) private var auth

    enum LoginMethod: String, CaseIterable, Identifiable {
        case qrCode = "扫码 / 跳转 App"
        case cookie = "Cookie 登录"
        var id: String { rawValue }
    }

    @State private var method: LoginMethod = .qrCode
    @State private var cookieInput = ""
    @State private var cookieError: String?
    @State private var isSubmittingCookie = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    // Header
                    VStack(spacing: 8) {
                        Image(systemName: "music.note.house.fill")
                            .font(.system(size: 42))
                            .foregroundStyle(AppTheme.accent)
                            .frame(width: 76, height: 76)
                            .liquidGlass(in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                        Text("连接网易云音乐账号")
                            .font(.title2.weight(.bold))

                        Text("网易云未开放第三方 OAuth 回调，支持保存二维码后一键跳转网易云 App 扫码授权，或直接粘贴 Cookie。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                    }
                    .padding(.top, 8)

                    Picker("登录方式", selection: $method) {
                        ForEach(LoginMethod.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)

                    if method == .qrCode {
                        qrLoginCard
                    } else {
                        cookieLoginCard
                    }

                    if let toast = auth.toastMessage {
                        Text(toast)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                    }

                    Button {
                        Task {
                            await auth.continueAsGuest()
                            dismiss()
                        }
                    } label: {
                        Text("先以游客身份体验")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 4)
                }
                .padding(20)
            }
            .navigationTitle("登录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") {
                        auth.stopQRPolling()
                        dismiss()
                    }
                }
            }
            .onAppear {
                if method == .qrCode {
                    auth.startQRLogin()
                }
            }
            .onDisappear {
                auth.stopQRPolling()
            }
            .onChange(of: auth.qrState) { _, newState in
                if newState == .authorized {
                    dismiss()
                }
            }
        }
    }

    // MARK: - QR Login Card
    private var qrLoginCard: some View {
        VStack(spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.white)
                    .frame(width: 216, height: 216)

                switch auth.qrState {
                case .idle, .loading:
                    ProgressView("正在生成二维码...")
                case .ready:
                    if let uiImage = auth.qrImage {
                        Image(uiImage: uiImage)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 188, height: 188)
                    }
                case .scanned(let nickname):
                    VStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 46))
                            .foregroundStyle(.green)
                        Text(nickname.map { "\($0) 已扫码" } ?? "已扫码")
                            .font(.headline)
                            .foregroundStyle(.black)
                        Text("请在网易云音乐 App 点击确认登录")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                case .expired:
                    VStack(spacing: 10) {
                        Image(systemName: "arrow.clockwise.circle.fill")
                            .font(.system(size: 42))
                            .foregroundStyle(AppTheme.accent)
                        Text("二维码已过期")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.black)
                        Button("刷新二维码") {
                            auth.startQRLogin()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                case .authorized:
                    Label("授权成功", systemImage: "checkmark.seal.fill")
                        .font(.headline)
                        .foregroundStyle(.green)
                case .error(let msg):
                    VStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.title)
                            .foregroundStyle(.orange)
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(.black)
                            .multilineTextAlignment(.center)
                        Button("重试") {
                            auth.startQRLogin()
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(14)
                }
            }
            .shadow(color: .black.opacity(0.12), radius: 14, y: 6)

            // One-tap Save QR & Open NetEase Cloud Music App
            Button {
                Task { await auth.saveQRAndOpenNetEaseApp() }
            } label: {
                Label("保存二维码并打开网易云音乐", systemImage: "arrow.up.forward.app.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .liquidGlassCapsule(tint: AppTheme.accent, interactive: true)
            }
            .disabled(auth.qrImage == nil)

            Text("单机使用步骤：点击上方按钮自动存图并拉起网易云音乐 → 右上角扫一扫 → 选择相册二维码 → 确认授权后切回本 App。")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(20)
        .liquidGlassCard(cornerRadius: 24)
    }

    // MARK: - Cookie Login Card
    private var cookieLoginCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("粘贴网易云 MUSIC_U Cookie")
                .font(.subheadline.weight(.semibold))

            TextEditor(text: $cookieInput)
                .font(.footnote.monospaced())
                .frame(height: 110)
                .padding(8)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.secondary.opacity(0.25), lineWidth: 1)
                }

            if let cookieError {
                Text(cookieError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Button {
                Task {
                    isSubmittingCookie = true
                    cookieError = nil
                    defer { isSubmittingCookie = false }
                    do {
                        try await auth.loginWithCookie(cookieInput)
                        dismiss()
                    } catch {
                        cookieError = error.localizedDescription
                    }
                }
            } label: {
                HStack {
                    if isSubmittingCookie {
                        ProgressView().tint(.white)
                    }
                    Text("验证并登录")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .liquidGlassCapsule(tint: AppTheme.accent, interactive: true)
            }
            .disabled(cookieInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSubmittingCookie)
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 22)
    }
}
