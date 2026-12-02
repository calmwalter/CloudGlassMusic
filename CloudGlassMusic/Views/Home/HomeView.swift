import SwiftUI

struct HomeView: View {
    let api: NetEaseAPIClient
    let onShowLogin: () -> Void
    let onShowSettings: () -> Void

    @Environment(AuthManager.self) private var auth
    @Environment(AudioPlayerManager.self) private var player

    @State private var featuredPlaylists: [Playlist] = DemoCatalog.samplePlaylists
    @State private var dailyTracks: [Track] = DemoCatalog.sampleTracks
    @State private var isLoading = false
    @State private var statusBanner: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if let statusBanner {
                        HStack(spacing: 10) {
                            Image(systemName: "network.slash")
                                .foregroundStyle(AppTheme.accent)
                            Text(statusBanner)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("设置") {
                                onShowSettings()
                            }
                            .font(.caption.weight(.semibold))
                        }
                        .padding(14)
                        .liquidGlassCard(cornerRadius: 16)
                        .padding(.horizontal, 20)
                    }

                    // Featured Apple Music Hero Cards
                    sectionHeader("为你精选", subtitle: "网易云音乐推荐")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            ForEach(featuredPlaylists.prefix(6)) { playlist in
                                NavigationLink(value: playlist) {
                                    FeaturedPlaylistCard(playlist: playlist)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 20)
                    }

                    // Daily Recommendations
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            sectionHeader(
                                auth.isLoggedIn ? "每日推荐" : "精选单曲",
                                subtitle: auth.isLoggedIn ? "根据你的口味生成" : "登录网易云解锁每日推荐"
                            )
                            Spacer()
                            if !dailyTracks.isEmpty {
                                Button {
                                    player.playPlaylist(dailyTracks)
                                } label: {
                                    Label("播放全部", systemImage: "play.fill")
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .liquidGlassCapsule(tint: AppTheme.accent, interactive: true)
                                }
                                .padding(.trailing, 20)
                            }
                        }

                        VStack(spacing: 10) {
                            ForEach(dailyTracks.prefix(6)) { track in
                                TrackRowView(
                                    track: track,
                                    isCurrent: player.currentTrack?.id == track.id
                                ) {
                                    player.play(track: track, in: dailyTracks)
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                    }

                    // Recently Played
                    if !player.recentTracks.isEmpty {
                        sectionHeader("最近播放", subtitle: nil)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                ForEach(player.recentTracks.prefix(10)) { track in
                                    Button {
                                        player.play(track: track, in: player.recentTracks)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 8) {
                                            ArtworkImage(url: track.artworkURL(size: 320), cornerRadius: 14)
                                                .frame(width: 144, height: 144)
                                                .shadow(color: .black.opacity(0.14), radius: 10, y: 5)
                                            Text(track.name)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(.primary)
                                                .lineLimit(1)
                                            Text(track.artistNames)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                        .frame(width: 144, alignment: .leading)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 20)
                        }
                    }

                    Spacer().frame(height: 110)
                }
                .padding(.top, 8)
            }
            .navigationTitle("主页")
            .navigationDestination(for: Playlist.self) { playlist in
                PlaylistDetailView(playlist: playlist, api: api)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    AdaptiveGlassContainer(spacing: 8) {
                        HStack(spacing: 10) {
                            Button {
                                onShowSettings()
                            } label: {
                                Image(systemName: "slider.horizontal.3")
                                    .font(.body.weight(.medium))
                            }

                            Button {
                                onShowLogin()
                            } label: {
                                if let avatar = auth.user?.avatarUrl, let url = URL(string: avatar) {
                                    AsyncImage(url: url) { image in
                                        image.resizable().scaledToFill()
                                    } placeholder: {
                                        Image(systemName: "person.crop.circle.fill")
                                    }
                                    .frame(width: 30, height: 30)
                                    .clipShape(Circle())
                                } else {
                                    Image(systemName: "person.crop.circle.fill")
                                        .font(.title3)
                                        .foregroundStyle(AppTheme.accent)
                                }
                            }
                        }
                    }
                }
            }
            .refreshable {
                await loadHomeContent()
            }
            .task {
                await loadHomeContent()
            }
        }
    }

    private func sectionHeader(_ title: String, subtitle: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.title2.weight(.bold))
            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 20)
    }

    private func loadHomeContent() async {
        isLoading = true
        defer { isLoading = false }

        do {
            async let playlistsTask = api.fetchPersonalizedPlaylists(limit: 10)
            async let songsTask: [Track] = auth.isLoggedIn
                ? (try? await api.fetchDailyRecommendSongs()) ?? []
                : (try? await api.fetchNewSongs(limit: 12)) ?? []

            let playlists = try await playlistsTask
            let songs = await songsTask

            if !playlists.isEmpty {
                featuredPlaylists = playlists
            }
            if !songs.isEmpty {
                dailyTracks = songs
            }
            statusBanner = nil
        } catch {
            statusBanner = "尚未连接到网易云 API（\(api.baseURLString)），当前展示演示数据。"
        }
    }
}

// MARK: - Apple Music Hero Playlist Card
private struct FeaturedPlaylistCard: View {
    let playlist: Playlist

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            ArtworkImage(url: playlist.coverURL(size: 640), cornerRadius: 22)
                .frame(width: 256, height: 310)

            LinearGradient(
                colors: [.clear, .black.opacity(0.25), .black.opacity(0.78)],
                startPoint: .top,
                endPoint: .bottom
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

            VStack(alignment: .leading, spacing: 5) {
                Text("网易云歌单")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .liquidGlassCapsule(interactive: false, clear: true)

                Text(playlist.name)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)

                Text("\(playlist.formattedPlayCount) 次播放")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.76))
            }
            .padding(16)
        }
        .frame(width: 256, height: 310)
        .shadow(color: .black.opacity(0.22), radius: 14, y: 8)
    }
}

// MARK: - Reusable Track Row
struct TrackRowView: View {
    let track: Track
    let isCurrent: Bool
    var indexNumber: Int? = nil
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                if let indexNumber {
                    Text("\(indexNumber)")
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(isCurrent ? AppTheme.accent : .secondary)
                        .frame(width: 24)
                } else {
                    ArtworkImage(url: track.artworkURL(size: 160), cornerRadius: 10)
                        .frame(width: 50, height: 50)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(track.name)
                            .font(.body.weight(.medium))
                            .foregroundStyle(isCurrent ? AppTheme.accent : .primary)
                            .lineLimit(1)

                        if track.isVIP {
                            Text("VIP")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(AppTheme.accent)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(AppTheme.accent.opacity(0.14), in: Capsule())
                        }
                    }

                    Text("\(track.artistNames) · \(track.album.name)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                if isCurrent {
                    Image(systemName: "waveform")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)
                } else {
                    Image(systemName: "ellipsis")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .liquidGlassCard(
            cornerRadius: 16,
            tint: isCurrent ? AppTheme.accent.opacity(0.4) : nil
        )
    }
}
