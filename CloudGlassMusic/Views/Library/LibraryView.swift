import SwiftUI

struct LibraryView: View {
    let api: NetEaseAPIClient
    let onShowLogin: () -> Void

    @Environment(AuthManager.self) private var auth
    @State private var userPlaylists: [Playlist] = []
    @State private var isLoading = false

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if let user = auth.user {
                        // Logged-in user card
                        HStack(spacing: 14) {
                            AsyncImage(url: user.avatarUrl.flatMap(URL.init)) { image in
                                image.resizable().scaledToFill()
                            } placeholder: {
                                Image(systemName: "person.crop.circle.fill")
                                    .font(.largeTitle)
                                    .foregroundStyle(AppTheme.accent)
                            }
                            .frame(width: 54, height: 54)
                            .clipShape(Circle())

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(user.nickname)
                                        .font(.headline)
                                    if user.isVIP {
                                        Text("黑胶 VIP")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(AppTheme.accent, in: Capsule())
                                    }
                                }
                                Text("已同步 \(userPlaylists.count) 个网易云歌单")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(16)
                        .liquidGlassCard(cornerRadius: 20)
                        .padding(.horizontal, 20)
                    } else {
                        // Prompt to sign in with NetEase
                        VStack(alignment: .leading, spacing: 12) {
                            Text("同步你的网易云音乐资料库")
                                .font(.headline)
                            Text("登录后可访问“我喜欢的音乐”、自建歌单、收藏歌单、每日推荐与黑胶无损音质。")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Button {
                                onShowLogin()
                            } label: {
                                Label("扫码授权登录网易云", systemImage: "qrcode")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .liquidGlassCapsule(tint: AppTheme.accent, interactive: true)
                            }
                        }
                        .padding(18)
                        .liquidGlassCard(cornerRadius: 22)
                        .padding(.horizontal, 20)
                    }

                    // Playlists Grid
                    if !userPlaylists.isEmpty {
                        Text("我的歌单")
                            .font(.title2.weight(.bold))
                            .padding(.horizontal, 20)

                        LazyVGrid(columns: columns, spacing: 16) {
                            ForEach(userPlaylists) { playlist in
                                NavigationLink(value: playlist) {
                                    VStack(alignment: .leading, spacing: 8) {
                                        ArtworkImage(url: playlist.coverURL(size: 400), cornerRadius: 16)
                                            .aspectRatio(1, contentMode: .fit)
                                            .shadow(color: .black.opacity(0.14), radius: 8, y: 4)

                                        Text(playlist.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)

                                        Text("\(playlist.trackCount) 首歌曲")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 20)
                    } else if isLoading {
                        ProgressView("正在同步歌单...")
                            .frame(maxWidth: .infinity)
                            .padding(.top, 40)
                    }

                    Spacer().frame(height: 110)
                }
                .padding(.top, 8)
            }
            .navigationTitle("资料库")
            .navigationDestination(for: Playlist.self) { playlist in
                PlaylistDetailView(playlist: playlist, api: api)
            }
            .refreshable {
                await loadUserPlaylists()
            }
            .task(id: auth.user?.userId) {
                await loadUserPlaylists()
            }
        }
    }

    private func loadUserPlaylists() async {
        guard let uid = auth.user?.userId else {
            userPlaylists = []
            return
        }
        isLoading = true
        defer { isLoading = false }
        if let list = try? await api.fetchUserPlaylists(uid: uid) {
            userPlaylists = list
        }
    }
}
