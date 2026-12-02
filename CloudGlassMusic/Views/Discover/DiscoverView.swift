import SwiftUI

struct DiscoverView: View {
    let api: NetEaseAPIClient
    @Environment(AudioPlayerManager.self) private var player

    @State private var toplists: [Playlist] = DemoCatalog.samplePlaylists
    @State private var newSongs: [Track] = DemoCatalog.sampleTracks

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    // Official NetEase Charts
                    Text("网易云排行榜")
                        .font(.title2.weight(.bold))
                        .padding(.horizontal, 20)

                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(toplists.prefix(8)) { playlist in
                            NavigationLink(value: playlist) {
                                VStack(alignment: .leading, spacing: 8) {
                                    ArtworkImage(url: playlist.coverURL(size: 400), cornerRadius: 16)
                                        .aspectRatio(1, contentMode: .fit)
                                        .shadow(color: .black.opacity(0.14), radius: 8, y: 4)

                                    Text(playlist.name)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)

                                    Text("\(playlist.formattedPlayCount) 播放")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)

                    // New Releases
                    Text("最新音乐")
                        .font(.title2.weight(.bold))
                        .padding(.horizontal, 20)

                    VStack(spacing: 10) {
                        ForEach(newSongs.prefix(10)) { track in
                            TrackRowView(
                                track: track,
                                isCurrent: player.currentTrack?.id == track.id
                            ) {
                                player.play(track: track, in: newSongs)
                            }
                        }
                    }
                    .padding(.horizontal, 20)

                    Spacer().frame(height: 110)
                }
                .padding(.top, 8)
            }
            .navigationTitle("新发现")
            .navigationDestination(for: Playlist.self) { playlist in
                PlaylistDetailView(playlist: playlist, api: api)
            }
            .refreshable {
                await loadDiscovery()
            }
            .task {
                await loadDiscovery()
            }
        }
    }

    private func loadDiscovery() async {
        if let lists = try? await api.fetchTopLists(), !lists.isEmpty {
            toplists = lists
        }
        if let songs = try? await api.fetchNewSongs(limit: 12), !songs.isEmpty {
            newSongs = songs
        }
    }
}
