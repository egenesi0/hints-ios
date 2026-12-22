import AVFoundation
import Observation

/// Plays 30-second previews. The next card's preview loads while this one plays.
@MainActor
@Observable
final class AudioPreviewPlayer {
    private(set) var isPlaying = false
    private(set) var elapsed = 0.0
    private(set) var duration = 30.0

    @ObservationIgnored private var current: (url: URL, player: AVPlayer)?
    @ObservationIgnored private var next: (url: URL, player: AVPlayer)?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var isFrozen = false

    var progress: Double { duration > 0 ? min(elapsed / duration, 1) : 0 }

    func load(_ url: URL?, next nextURL: URL? = nil, autoplay: Bool) {
        guard !isFrozen else { return }
        if url != current?.url || url == nil {
            if let old = current?.player { fadeOut(old) }
            stopTicking()
            isPlaying = false
            elapsed = 0
            duration = 30
            if let next, next.url == url {
                current = next
            } else {
                current = url.map { ($0, AVPlayer(url: $0)) }
            }
            next = nil
            if autoplay { play() }
        }
        if let nextURL, nextURL != next?.url, nextURL != current?.url {
            next = (nextURL, AVPlayer(url: nextURL))
        }
    }

    func toggle() { isPlaying ? pause() : play() }

    func play() {
        guard !isFrozen, let player = current?.player else { return }
        // No mixing: a preview pauses whatever else was playing.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        player.volume = 1
        player.play()
        isPlaying = true
        startTicking(player)
    }

    func pause() {
        guard !isFrozen else { return }
        current?.player.pause()
        isPlaying = false
        stopTicking()
    }

    /// A fixed picture of a playing preview, for screenshots.
    func freeze(at seconds: Double) {
        isFrozen = true
        isPlaying = true
        elapsed = seconds
    }

    private func startTicking(_ player: AVPlayer) {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(200))
                guard !Task.isCancelled, let self else { return }
                self.tick(player)
            }
        }
    }

    private func stopTicking() {
        ticker?.cancel()
        ticker = nil
    }

    private func tick(_ player: AVPlayer) {
        elapsed = max(0, player.currentTime().seconds)
        if let length = player.currentItem?.duration.seconds, length.isFinite, length > 0 { duration = length }
        if elapsed >= duration - 0.1 {
            pause()
            player.seek(to: .zero)
            elapsed = 0
        } else if player.rate == 0 {
            pause() // a phone call, or headphones pulled out
        }
    }

    private func fadeOut(_ player: AVPlayer) {
        Task {
            for step in (0..<10).reversed() {
                player.volume = Float(step) / 10
                try? await Task.sleep(for: .milliseconds(20))
            }
            player.pause()
        }
    }
}
