import SwiftUI

struct MiniPlayerView: View {
    @Environment(AudioPlayerManager.self) private var player

    let isEmbeddedInAccessory: Bool
    let onExpand: () -> Void

    var body: some View {
        let track = player.currentTrack

        HStack(spacing: 12) {
            ArtworkImage(url: track?.artworkURL(size: 160), cornerRadius: 8)
                .frame(width: 40, height: 40)
                .shadow(color: .black.opacity(0.18), radius: 6, y: 3)

            VStack(alignment: .leading, spacing: 2) {
                Text(track?.name ?? "未在播放")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(track?.artistNames ?? "点击任意歌曲开始播放")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            AdaptiveGlassContainer(spacing: 8) {
                HStack(spacing: 16) {
                    Button {
                        player.togglePlayPause()
                    } label: {
                        Group {
                            if player.isLoadingAudio {
                                ProgressView()
                                    .controlSize(.small)
                            } else {
                                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.title3)
                                    .contentTransition(.symbolEffect(.replace))
                            }
                        }
                        .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)

                    Button {
                        player.nextTrack()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.body)
                            .frame(width: 26, height: 26)
                    }
                    .buttonStyle(.plain)
                }
            }
            .foregroundStyle(.primary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .onTapGesture {
            onExpand()
        }
        .modifier(MiniPlayerChrome(isEmbeddedInAccessory: isEmbeddedInAccessory))
    }
}

private struct MiniPlayerChrome: ViewModifier {
    let isEmbeddedInAccessory: Bool

    func body(content: Content) -> some View {
        if isEmbeddedInAccessory {
            // Inside iOS 26 tabViewBottomAccessory, the system provides the Liquid Glass capsule
            content
        } else {
            content
                .liquidGlassCapsule(interactive: true)
        }
    }
}
