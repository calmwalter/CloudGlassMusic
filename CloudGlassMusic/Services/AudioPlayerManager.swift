import AVFoundation
import Foundation
import MediaPlayer
import Observation
import UIKit

@MainActor
@Observable
final class AudioPlayerManager {
    private let api: NetEaseAPIClient
    private let player = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?

    var queue: [Track] = DemoCatalog.sampleTracks
    var currentIndex: Int = 0
    var currentTrack: Track? {
        guard queue.indices.contains(currentIndex) else { return nil }
        return queue[currentIndex]
    }

    var isPlaying: Bool = false
    var isLoadingAudio: Bool = false
    var currentTime: TimeInterval = 0
    var duration: TimeInterval = 0
    var preferredQuality: AudioQuality = .exhigh
    var isShuffleEnabled: Bool = false
    var repeatMode: RepeatMode = .all
    var lyrics: [LyricLine] = []
    var playbackError: String?
    var recentTracks: [Track] = DemoCatalog.sampleTracks

    var progress: Double {
        guard duration > 0 else { return 0 }
        return min(max(currentTime / duration, 0), 1)
    }

    var activeLyricIndex: Int? {
        guard !lyrics.isEmpty else { return nil }
        var idx: Int?
        for (i, line) in lyrics.enumerated() {
            if line.time <= currentTime + 0.25 {
                idx = i
            } else {
                break
            }
        }
        return idx
    }

    init(api: NetEaseAPIClient) {
        self.api = api
        configureAudioSession()
        configureRemoteCommands()
        observePlayerProgress()
    }

    // MARK: - Playback Controls
    func play(track: Track, in list: [Track]? = nil) {
        if let list, !list.isEmpty {
            queue = list
            currentIndex = list.firstIndex(of: track) ?? 0
        } else if let existingIndex = queue.firstIndex(of: track) {
            currentIndex = existingIndex
        } else {
            queue.insert(track, at: 0)
            currentIndex = 0
        }

        recordRecent(track)
        loadAndPlayCurrent()
    }

    func playPlaylist(_ tracks: [Track], shuffled: Bool = false) {
        guard !tracks.isEmpty else { return }
        isShuffleEnabled = shuffled
        queue = shuffled ? tracks.shuffled() : tracks
        currentIndex = 0
        if let first = queue.first {
            recordRecent(first)
        }
        loadAndPlayCurrent()
    }

    func togglePlayPause() {
        if player.currentItem == nil {
            loadAndPlayCurrent()
            return
        }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
        updateNowPlayingInfo()
    }

    func nextTrack() {
        guard !queue.isEmpty else { return }
        if isShuffleEnabled && queue.count > 1 {
            var nextIdx = Int.random(in: 0..<queue.count)
            if nextIdx == currentIndex {
                nextIdx = (currentIndex + 1) % queue.count
            }
            currentIndex = nextIdx
        } else {
            currentIndex = (currentIndex + 1) % queue.count
        }
        if let track = currentTrack {
            recordRecent(track)
        }
        loadAndPlayCurrent()
    }

    func previousTrack() {
        guard !queue.isEmpty else { return }
        if currentTime > 3.0 {
            seek(to: 0)
            return
        }
        currentIndex = (currentIndex - 1 + queue.count) % queue.count
        loadAndPlayCurrent()
    }

    func seek(to time: TimeInterval) {
        let cmTime = CMTime(seconds: max(0, time), preferredTimescale: 600)
        player.seek(to: cmTime, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = time
        updateNowPlayingInfo()
    }

    func cycleRepeatMode() {
        repeatMode = repeatMode.next
    }

    func toggleShuffle() {
        isShuffleEnabled.toggle()
    }

    // MARK: - Load Audio & Lyrics
    private func loadAndPlayCurrent() {
        guard let track = currentTrack else { return }
        playbackError = nil
        isLoadingAudio = true
        currentTime = 0
        duration = track.durationSeconds
        lyrics = []

        Task {
            async let urlTask = fetchBestPlayableURL(for: track)
            async let lyricTask = try? api.fetchLyrics(trackId: track.id)

            do {
                let audioURL = try await urlTask
                guard currentTrack?.id == track.id else { return }

                let item = AVPlayerItem(url: audioURL)
                player.replaceCurrentItem(with: item)
                player.play()
                isPlaying = true
                isLoadingAudio = false

                attachEndObserver(for: item)
                updateNowPlayingInfo()
            } catch {
                guard currentTrack?.id == track.id else { return }
                isLoadingAudio = false
                isPlaying = false
                playbackError = error.localizedDescription
            }

            if let loadedLyrics = await lyricTask, currentTrack?.id == track.id {
                lyrics = loadedLyrics
            }
        }
    }

    private func fetchBestPlayableURL(for track: Track) async throws -> URL {
        do {
            return try await api.fetchSongURL(trackId: track.id, quality: preferredQuality)
        } catch {
            // Automatic fallback to standard quality if lossless/VIP stream is unavailable
            if preferredQuality != .standard {
                return try await api.fetchSongURL(trackId: track.id, quality: .standard)
            }
            throw error
        }
    }

    private func recordRecent(_ track: Track) {
        recentTracks.removeAll { $0.id == track.id }
        recentTracks.insert(track, at: 0)
        if recentTracks.count > 20 {
            recentTracks = Array(recentTracks.prefix(20))
        }
    }

    // MARK: - AVAudioSession & Lock Screen Controls
    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
        } catch {
            // Ignore in simulator environments where audio hardware is unavailable
        }
    }

    private func observePlayerProgress() {
        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                let seconds = CMTimeGetSeconds(time)
                if seconds.isFinite {
                    self.currentTime = seconds
                }
                if let itemDuration = self.player.currentItem?.duration {
                    let dur = CMTimeGetSeconds(itemDuration)
                    if dur.isFinite && dur > 0 {
                        self.duration = dur
                    }
                }
            }
        }
    }

    private func attachEndObserver(for item: AVPlayerItem) {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                switch self.repeatMode {
                case .one:
                    self.seek(to: 0)
                    self.player.play()
                case .all:
                    self.nextTrack()
                case .off:
                    if self.currentIndex < self.queue.count - 1 {
                        self.nextTrack()
                    } else {
                        self.isPlaying = false
                    }
                }
            }
        }
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.isPlaying else { return }
                self.togglePlayPause()
            }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPlaying else { return }
                self.togglePlayPause()
            }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.nextTrack() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previousTrack() }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            Task { @MainActor in self?.seek(to: posEvent.positionTime) }
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        guard let track = currentTrack else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.name,
            MPMediaItemPropertyArtist: track.artistNames,
            MPMediaItemPropertyAlbumTitle: track.album.name,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info

        if let url = track.artworkURL(size: 512) {
            Task {
                if let (data, _) = try? await URLSession.shared.data(from: url),
                   let image = UIImage(data: data) {
                    let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                    info[MPMediaItemPropertyArtwork] = artwork
                    MPNowPlayingInfoCenter.default().nowPlayingInfo = info
                }
            }
        }
    }
}
