import SwiftUI

struct SettingsSheetView: View {
    let api: NetEaseAPIClient
    let onShowLogin: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AuthManager.self) private var auth
    @Environment(AudioPlayerManager.self) private var player

    @State private var baseURLInput: String
    @State private var testStatus: String?

    init(api: NetEaseAPIClient, onShowLogin: @escaping () -> Void) {
        self.api = api
        self.onShowLogin = onShowLogin
        self._baseURLInput = State(initialValue: api.baseURLString)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("网易云音乐账号") {
                    if let user = auth.user {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(user.nickname)
                                    .font(.headline)
                                Text(user.isVIP ? "黑胶 VIP 会员" : "普通用户")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("退出登录", role: .destructive) {
                                auth.logout()
                            }
                        }
                    } else {
                        Button("登录网易云音乐账号") {
                            onShowLogin()
                        }
                    }
                }

                Section {
                    TextField("例如：https://your-netease-api.example.com", text: $baseURLInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)

                    Button("保存并测试连接") {
                        api.baseURLString = baseURLInput
                        Task { await testConnection() }
                    }

                    if let testStatus {
                        Text(testStatus)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("网易云 API 服务地址")
                } footer: {
                    Text("部署开源的 NeteaseCloudMusicApiEnhanced 或 ncm-api-rs 后，在此填入你的局域网或公网 HTTPS 地址。真机调试请填写 Mac 的局域网地址而非 localhost。")
                }

                Section("音频与播放") {
                    Picker("默认音质", selection: Bindable(player).preferredQuality) {
                        ForEach(AudioQuality.allCases) { quality in
                            Text(quality.displayName).tag(quality)
                        }
                    }
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        api.baseURLString = baseURLInput
                        dismiss()
                    }
                }
            }
        }
    }

    private func testConnection() async {
        testStatus = "正在测试连接..."
        do {
            let lists = try await api.fetchTopLists()
            testStatus = "连接成功！已获取到 \(lists.count) 个网易云榜单。"
        } catch {
            testStatus = "连接失败：\(error.localizedDescription)"
        }
    }
}
