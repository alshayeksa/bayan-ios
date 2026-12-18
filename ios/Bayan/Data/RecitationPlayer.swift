import AVFoundation
import MediaPlayer
import Observation
import UIKit

/// Plays recitations verse by verse: streaming, repetition, moving on to the
/// next verse, and the lock-screen controls.
@MainActor
@Observable
final class RecitationPlayer {
    enum Status { case idle, loading, playing, paused }

    private(set) var status: Status = .idle
    /// The verse being recited, or the last one while nothing plays.
    private(set) var verse: VerseKey?
    private(set) var errorMessage: String?

    /// The verse whose words should stand out on the page.
    var activeVerse: VerseKey? { status == .idle ? nil : verse }

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private let downloads = RecitationCache()
    @ObservationIgnored private var queue = PlaybackQueue(mode: .off)
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var statusObservation: NSKeyValueObservation?
    @ObservationIgnored private var itemObservation: NSKeyValueObservation?

    init(settings: AppSettings) {
        self.settings = settings
        observePlayer()
        configureRemoteCommands()
    }

    // MARK: - Controls

    func play(_ verse: VerseKey) {
        queue = PlaybackQueue(mode: settings.repeatMode)
        start(verse)
    }

    func toggle(_ verse: VerseKey) {
        if self.verse == verse, status != .idle { togglePause() } else { play(verse) }
    }

    func togglePause() {
        switch status {
        case .playing, .loading:
            player.pause()
            status = .paused
        case .paused:
            player.play()
            status = .playing
        case .idle:
            if let verse { play(verse) }
        }
        updateNowPlaying()
    }

    func next() {
        if let verse, let following = QuranIndex.verse(after: verse) { play(following) }
    }

    func previous() {
        if let verse, let earlier = QuranIndex.verse(before: verse) { play(earlier) }
    }

    func stop() {
        finish()
        verse = nil
    }

    func dismissError() { errorMessage = nil }

    /// Applies a new repeat choice to the verse already playing.
    func repeatModeChanged() { queue = PlaybackQueue(mode: settings.repeatMode) }

    func reciterChanged() {
        if let verse, status != .idle { play(verse) }
    }

    // MARK: - Playback

    private func start(_ verse: VerseKey) {
        guard let remote = settings.reciter.audioURL(for: verse) else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            fail()
            return
        }
        self.verse = verse
        errorMessage = nil
        status = .loading

        let reciter = settings.reciter
        let item = AVPlayerItem(url: downloads.localFile(for: verse, reciter: reciter) ?? remote)
        itemObservation = item.observe(\.status) { [weak self] item, _ in
            let failed = item.status == .failed
            Task { @MainActor in
                guard failed, let self, self.player.currentItem === item else { return }
                self.fail()
            }
        }
        player.replaceCurrentItem(with: item)
        player.play()
        updateNowPlaying()

        // Keep this verse for repeats, and the following one for a short gap.
        downloads.store(verse, reciter: reciter)
        if settings.continuousPlayback, let following = QuranIndex.verse(after: verse) {
            downloads.store(following, reciter: reciter)
        }
    }

    private func verseFinished() {
        guard let verse else { return }
        switch queue.next(after: verse, continues: settings.continuousPlayback) {
        case .replay:
            player.seek(to: .zero)
            player.play()
        case .advance(let following):
            play(following)
        case .stop:
            finish()
        }
    }

    /// Ends playback but remembers the verse, so it can be started again.
    private func finish() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        itemObservation = nil
        status = .idle
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func fail() {
        finish()
        errorMessage = "تعذر تشغيل التلاوة. تحقق من اتصالك بالإنترنت ثم حاول مجددًا."
    }

    private func observePlayer() {
        statusObservation = player.observe(\.timeControlStatus) { [weak self] player, _ in
            let timeControl = player.timeControlStatus
            Task { @MainActor in
                guard let self, self.status == .loading || self.status == .playing else { return }
                switch timeControl {
                case .playing: self.status = .playing
                case .waitingToPlayAtSpecifiedRate: self.status = .loading
                default: break
                }
                self.updateNowPlaying()
            }
        }

        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let finished = (notification.object as? AVPlayerItem).map(ObjectIdentifier.init)
            MainActor.assumeIsolated {
                guard let self, let current = self.player.currentItem,
                      finished == ObjectIdentifier(current) else { return }
                self.verseFinished()
            }
        })
        observers.append(center.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let type = (notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt)
                .flatMap(AVAudioSession.InterruptionType.init)
            let options = AVAudioSession.InterruptionOptions(
                rawValue: notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            )
            MainActor.assumeIsolated {
                guard let self, self.status != .idle else { return }
                if type == .began {
                    self.status = .paused
                } else if options.contains(.shouldResume), self.status == .paused {
                    self.togglePause()
                }
            }
        })
        // Unplugged headphones pause the recitation instead of switching to the speaker.
        observers.append(center.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let reason = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            MainActor.assumeIsolated {
                guard let self, reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue,
                      self.status == .playing || self.status == .loading else { return }
                self.togglePause()
            }
        })
    }

    // MARK: - Lock screen

    private func configureRemoteCommands() {
        let commands = MPRemoteCommandCenter.shared()
        func handle(_ command: MPRemoteCommand, _ action: @escaping @MainActor (RecitationPlayer) -> Void) {
            command.addTarget { [weak self] _ in
                Task { @MainActor in
                    if let self { action(self) }
                }
                return .success
            }
        }
        handle(commands.playCommand) { if $0.status == .paused { $0.togglePause() } }
        handle(commands.pauseCommand) { if $0.status != .paused { $0.togglePause() } }
        handle(commands.togglePlayPauseCommand) { $0.togglePause() }
        handle(commands.nextTrackCommand) { $0.next() }
        handle(commands.previousTrackCommand) { $0.previous() }
    }

    private func updateNowPlaying() {
        guard let verse, status != .idle else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: "سورة \(QuranIndex.surahName(verse.surah)) · آية \(verse.ayah.arabic)",
            MPMediaItemPropertyArtist: settings.reciter.name,
            MPMediaItemPropertyAlbumTitle: "مصحف بيان",
            MPNowPlayingInfoPropertyPlaybackRate: status == .playing ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: player.currentTime().seconds
        ]
        if let duration = player.currentItem?.duration, duration.isNumeric {
            info[MPMediaItemPropertyPlaybackDuration] = duration.seconds
        }
        if let image = UIImage(named: "Artwork") {
            info[MPMediaItemPropertyArtwork] = Self.artwork(image)
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    /// The system asks for the image on its own queue, so the handler must not
    /// inherit this class's main-actor isolation.
    private nonisolated static func artwork(_ image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }
}

/// Verse files kept in Caches, where the system may reclaim them. Makes repeats
/// and the step to the next verse independent of the network.
private final class RecitationCache {
    private let folder = URL.cachesDirectory.appending(path: "recitations")

    private func file(for verse: VerseKey, reciter: Reciter) -> URL {
        folder.appending(path: "\(reciter.id)/\(verse.surah)-\(verse.ayah).mp3")
    }

    func localFile(for verse: VerseKey, reciter: Reciter) -> URL? {
        let url = file(for: verse, reciter: reciter)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func store(_ verse: VerseKey, reciter: Reciter) {
        guard localFile(for: verse, reciter: reciter) == nil,
              let remote = reciter.audioURL(for: verse) else { return }
        let target = file(for: verse, reciter: reciter)
        URLSession.shared.downloadTask(with: remote) { temporary, response, _ in
            guard let temporary, (response as? HTTPURLResponse)?.statusCode == 200 else { return }
            let manager = FileManager.default
            try? manager.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? manager.moveItem(at: temporary, to: target)
        }.resume()
    }
}
