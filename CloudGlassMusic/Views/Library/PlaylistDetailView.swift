import SwiftUI

struct PlaylistDetailView: View {
    let playlist: Playlist
    let api: NetEaseAPIClient

    @Environment(AudioPlayerManager.self) private var player
    @State private var tracks: [Track] = []
    @State private var isLoading = true

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                // Apple Music Centered Cover Header
                VStack(spacing: 14) {
                    ArtworkImage(url: playlist.coverURL(size: 800), cornerRadius: 20)
                        .frame(width: 236, height: 236)
                        .shadow(color: .black.opacity(0.28), radius: 22, y: 12)

                    Text(playlist.name)
                        .font(.title2.weight(.bold))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)

                    Text("\(playlist.creatorName) · \(playlist.formattedPlayCount) 次播放")
                        .font(.subheadline)
                        .foregroundStyle(AppTheme.accent)

                    if !playlist.description.isEmpty {
                        Text(playlist.description)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }

                    // Liquid Glass Play & Shuffle Capsules
                    AdaptiveGlassContainer(spacing: 14) {
                        HStack(spacing: 14) {
                            Button {
                                player.playPlaylist(tracks, shuffled: false)
                            } label: {
                                Label("播放", systemImage: "play.fill")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .liquidGlassCapsule(tint: AppTheme.accent, interactive: true)
                            }
                            .disabled(tracks.isEmpty)

                            Button {
                                player.playPlaylist(tracks, shuffled: true)
                            } label: {
                                Label("随机播放", systemImage: "shuffle")
                                    .font(.headline)
                                    .foregroundStyle(AppTheme.accent)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .liquidGlassCapsule(interactive: true)
                            }
                            .disabled(tracks.isEmpty)
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.top, 8)

                // Tracklist
                if isLoading {
                    ProgressView("正在加载歌单曲目...")
                        .padding(.top, 30)
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                            TrackRowView(
                                track: track,
                                isCurrent: player.currentTrack?.id == track.id,
                                indexNumber: index + 1
                            ) {
                                player.play(track: track, in: tracks)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }

                Spacer().frame(height: 110)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadTracks()
        }
    }

    private func loadTracks() async {
        isLoading = true
        defer { isLoading = false }
        if let fetched = try? await api.fetchPlaylistTracks(playlistId: playlist.id, limit: 100), !fetched.isEmpty {
            tracks = fetched
        } else {
            tracks = DemoCatalog.sampleTracks
        }
    }
}
