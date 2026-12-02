import SwiftUI

struct SearchView: View {
    let api: NetEaseAPIClient
    @Environment(AudioPlayerManager.self) private var player

    enum SearchScope: String, CaseIterable, Identifiable {
        case tracks = "单曲"
        case playlists = "歌单"
        var id: String { rawValue }
    }

    @State private var query = ""
    @State private var scope: SearchScope = .tracks
    @State private var hotKeywords: [String] = ["周杰伦", "陈奕迅", "林俊杰", "邓紫棋", "告五人", "City Pop", "Lo-Fi", "纯音乐"]
    @State private var trackResults: [Track] = []
    @State private var playlistResults: [Playlist] = []
    @State private var isSearching = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("热门搜索")
                            .font(.headline)
                            .padding(.horizontal, 20)

                        FlowTagGrid(tags: hotKeywords) { keyword in
                            query = keyword
                            Task { await performSearch() }
                        }
                        .padding(.horizontal, 20)
                    } else {
                        Picker("搜索类型", selection: $scope) {
                            ForEach(SearchScope.allCases) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal, 20)

                        if isSearching {
                            ProgressView("正在搜索网易云音乐...")
                                .frame(maxWidth: .infinity)
                                .padding(.top, 40)
                        } else if scope == .tracks {
                            if trackResults.isEmpty {
                                ContentUnavailableView.search(text: query)
                            } else {
                                LazyVStack(spacing: 10) {
                                    ForEach(trackResults) { track in
                                        TrackRowView(
                                            track: track,
                                            isCurrent: player.currentTrack?.id == track.id
                                        ) {
                                            player.play(track: track, in: trackResults)
                                        }
                                    }
                                }
                                .padding(.horizontal, 20)
                            }
                        } else {
                            if playlistResults.isEmpty {
                                ContentUnavailableView.search(text: query)
                            } else {
                                LazyVStack(spacing: 12) {
                                    ForEach(playlistResults) { playlist in
                                        NavigationLink(value: playlist) {
                                            HStack(spacing: 12) {
                                                ArtworkImage(url: playlist.coverURL(size: 200), cornerRadius: 12)
                                                    .frame(width: 56, height: 56)
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(playlist.name)
                                                        .font(.body.weight(.semibold))
                                                        .foregroundStyle(.primary)
                                                        .lineLimit(1)
                                                    Text("\(playlist.trackCount) 首 · \(playlist.formattedPlayCount) 播放")
                                                        .font(.caption)
                                                        .foregroundStyle(.secondary)
                                                }
                                                Spacer()
                                                Image(systemName: "chevron.right")
                                                    .font(.caption)
                                                    .foregroundStyle(.tertiary)
                                            }
                                            .padding(12)
                                            .liquidGlassCard(cornerRadius: 16)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 20)
                            }
                        }
                    }

                    Spacer().frame(height: 110)
                }
                .padding(.top, 8)
            }
            .navigationTitle("搜索")
            .searchable(text: $query, prompt: "搜索网易云歌曲、艺人、歌单")
            .onSubmit(of: .search) {
                Task { await performSearch() }
            }
            .onChange(of: scope) { _, _ in
                if !query.isEmpty {
                    Task { await performSearch() }
                }
            }
            .navigationDestination(for: Playlist.self) { playlist in
                PlaylistDetailView(playlist: playlist, api: api)
            }
            .task {
                if let words = try? await api.fetchHotSearchKeywords(), !words.isEmpty {
                    hotKeywords = Array(words.prefix(12))
                }
            }
        }
    }

    private func performSearch() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isSearching = true
        defer { isSearching = false }

        if scope == .tracks {
            trackResults = (try? await api.searchTracks(keywords: trimmed)) ?? []
        } else {
            playlistResults = (try? await api.searchPlaylists(keywords: trimmed)) ?? []
        }
    }
}

// MARK: - Glass Hot Search Tag Grid
private struct FlowTagGrid: View {
    let tags: [String]
    let onSelect: (String) -> Void

    private let columns = [
        GridItem(.adaptive(minimum: 84), spacing: 10)
    ]

    var body: some View {
        AdaptiveGlassContainer(spacing: 10) {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(tags, id: \.self) { tag in
                    Button {
                        onSelect(tag)
                    } label: {
                        Text(tag)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .liquidGlassCapsule(interactive: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
