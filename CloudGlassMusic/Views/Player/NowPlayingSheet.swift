import AVKit
import SwiftUI

struct NowPlayingSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AudioPlayerManager.self) private var player
    @Environment(AuthManager.self) private var auth

    @State private var showLyrics = false
    @State private var showQueue = false
    @State private var isScrubbing = false
    @State private var scrubValue: Double = 0

    var body: some View {
        ZStack {
            LiquidAmbientBackdrop(seed: player.currentTrack?.id ?? 1)

            VStack(spacing: 0) {
                // Grabber + Dismiss
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.9))
                            .frame(width: 38, height: 38)
                            .liquidGlass(in: Circle(), interactive: true, clear: true)
                    }

                    Spacer()

                    // Quality selector pill
                    Menu {
                        ForEach(AudioQuality.allCases) { quality in
                            Button {
                                player.preferredQuality = quality
                                if let current = player.currentTrack {
                                    player.play(track: current)
                                }
                            } label: {
                                if player.preferredQuality == quality {
                                    Label(quality.displayName, systemImage: "checkmark")
                                } else {
                                    Text(quality.displayName)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "waveform")
                                .font(.caption2.weight(.bold))
                            Text(player.preferredQuality.badgeText)
                                .font(.caption2.weight(.bold))
                        }
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .liquidGlassCapsule(interactive: true, clear: true)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)

                // Main Center Area: Artwork / Lyrics / Queue
                if showLyrics {
                    compactHeader
                        .padding(.top, 10)
                    LyricsView()
                } else if showQueue {
                    compactHeader
                        .padding(.top, 10)
                    queueView
                } else {
                    artworkHeroSection
                }

                // Error banner if song needs VIP or API offline
                if let error = player.playbackError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .liquidGlassCapsule(tint: .red, interactive: false)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 8)
                }

                // Progress Scrubber
                scrubberSection
                    .padding(.horizontal, 26)
                    .padding(.bottom, 16)

                // Transport Controls in Liquid Glass Container
                transportControls
                    .padding(.bottom, 26)

                // Bottom Utility Dock (Lyrics / AirPlay / Queue)
                bottomUtilityDock
                    .padding(.horizontal, 36)
                    .padding(.bottom, 22)
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Artwork Hero
    private var artworkHeroSection: some View {
        VStack(spacing: 26) {
            Spacer(minLength: 10)

            ArtworkImage(url: player.currentTrack?.artworkURL(size: 1000), cornerRadius: 20)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 326)
                .scaleEffect(player.isPlaying ? 1.0 : 0.86)
                .shadow(color: .black.opacity(0.45), radius: 28, x: 0, y: 18)
                .animation(.spring(response: 0.55, dampingFraction: 0.72), value: player.isPlaying)

            Spacer(minLength: 8)

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(player.currentTrack?.name ?? "未在播放")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text(player.currentTrack?.artistNames ?? "网易云音乐")
                        .font(.body)
                        .foregroundStyle(.white.opacity(0.74))
                        .lineLimit(1)
                }

                Spacer()

                if let track = player.currentTrack {
                    let liked = auth.isLiked(track.id)
                    Button {
                        Task { await auth.toggleLike(track) }
                    } label: {
                        Image(systemName: liked ? "heart.fill" : "heart")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(liked ? AppTheme.accent : .white.opacity(0.9))
                            .frame(width: 42, height: 42)
                            .liquidGlass(in: Circle(), interactive: true, clear: true)
                    }
                    .disabled(!auth.isLoggedIn)
                }
            }
            .padding(.horizontal, 26)
            .padding(.bottom, 12)
        }
    }

    // MARK: - Compact Header (Lyrics / Queue Mode)
    private var compactHeader: some View {
        HStack(spacing: 12) {
            ArtworkImage(url: player.currentTrack?.artworkURL(size: 200), cornerRadius: 10)
                .frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(player.currentTrack?.name ?? "")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(player.currentTrack?.artistNames ?? "")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 8)
    }

    // MARK: - Queue View
    private var queueView: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                HStack {
                    Text("待播清单")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Spacer()
                    Text("\(player.queue.count) 首")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)

                ForEach(Array(player.queue.enumerated()), id: \.element.id) { index, track in
                    let isCurrent = index == player.currentIndex
                    Button {
                        player.play(track: track, in: player.queue)
                    } label: {
                        HStack(spacing: 12) {
                            ArtworkImage(url: track.artworkURL(size: 160), cornerRadius: 8)
                                .frame(width: 46, height: 46)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(track.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(isCurrent ? AppTheme.secondaryAccent : .white)
                                    .lineLimit(1)
                                Text(track.artistNames)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.65))
                                    .lineLimit(1)
                            }
                            Spacer()
                            if isCurrent {
                                Image(systemName: "waveform")
                                    .foregroundStyle(AppTheme.secondaryAccent)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .liquidGlassCard(
                            cornerRadius: 14,
                            tint: isCurrent ? AppTheme.accent : nil
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 20)
                }
            }
            .padding(.bottom, 20)
        }
    }

    // MARK: - Scrubber
    private var scrubberSection: some View {
        VStack(spacing: 6) {
            Slider(
                value: Binding(
                    get: { isScrubbing ? scrubValue : player.currentTime },
                    set: { scrubValue = $0 }
                ),
                in: 0...max(player.duration, 1),
                onEditingChanged: { editing in
                    isScrubbing = editing
                    if !editing {
                        player.seek(to: scrubValue)
                    }
                }
            )
            .tint(.white)

            HStack {
                Text(formatTime(isScrubbing ? scrubValue : player.currentTime))
                Spacer()
                Text("-\(formatTime(max(player.duration - (isScrubbing ? scrubValue : player.currentTime), 0)))")
            }
            .font(.caption2.monospacedDigit().weight(.medium))
            .foregroundStyle(.white.opacity(0.68))
        }
    }

    // MARK: - Transport Controls
    private var transportControls: some View {
        AdaptiveGlassContainer(spacing: 24) {
            HStack(spacing: 24) {
                Button {
                    player.toggleShuffle()
                } label: {
                    Image(systemName: "shuffle")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(player.isShuffleEnabled ? AppTheme.secondaryAccent : .white.opacity(0.75))
                        .frame(width: 40, height: 40)
                }

                Button {
                    player.previousTrack()
                } label: {
                    Image(systemName: "backward.fill")
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .liquidGlass(in: Circle(), interactive: true, clear: true)
                }

                Button {
                    player.togglePlayPause()
                } label: {
                    Group {
                        if player.isLoadingAudio {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(.white)
                                .contentTransition(.symbolEffect(.replace))
                        }
                    }
                    .frame(width: 74, height: 74)
                    .liquidGlass(in: Circle(), tint: .white.opacity(0.18), interactive: true)
                }

                Button {
                    player.nextTrack()
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .liquidGlass(in: Circle(), interactive: true, clear: true)
                }

                Button {
                    player.cycleRepeatMode()
                } label: {
                    Image(systemName: player.repeatMode.symbolName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(player.repeatMode == .off ? .white.opacity(0.75) : AppTheme.secondaryAccent)
                        .frame(width: 40, height: 40)
                }
            }
        }
    }

    // MARK: - Bottom Dock
    private var bottomUtilityDock: some View {
        AdaptiveGlassContainer(spacing: 32) {
            HStack(spacing: 36) {
                Button {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                        showLyrics.toggle()
                        if showLyrics { showQueue = false }
                    }
                } label: {
                    Image(systemName: showLyrics ? "quote.bubble.fill" : "quote.bubble")
                        .font(.title3)
                        .foregroundStyle(showLyrics ? .white : .white.opacity(0.75))
                        .frame(width: 48, height: 40)
                        .liquidGlassCapsule(
                            tint: showLyrics ? .white.opacity(0.28) : nil,
                            interactive: true,
                            clear: !showLyrics
                        )
                }

                AirPlayRoutePicker()
                    .frame(width: 48, height: 40)
                    .liquidGlassCapsule(interactive: true, clear: true)

                Button {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                        showQueue.toggle()
                        if showQueue { showLyrics = false }
                    }
                } label: {
                    Image(systemName: "list.bullet")
                        .font(.title3)
                        .foregroundStyle(showQueue ? .white : .white.opacity(0.75))
                        .frame(width: 48, height: 40)
                        .liquidGlassCapsule(
                            tint: showQueue ? .white.opacity(0.28) : nil,
                            interactive: true,
                            clear: !showQueue
                        )
                }
            }
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

// MARK: - Native AirPlay Picker
private struct AirPlayRoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = .white.withAlphaComponent(0.85)
        picker.activeTintColor = UIColor(AppTheme.accent)
        picker.prioritizesVideoDevices = false
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
