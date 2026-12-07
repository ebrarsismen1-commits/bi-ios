import AVFoundation
import Foundation
import Observation

/// Which recordings in `bi/Sounds` go with a session. The music and the spoken guidance were
/// made with ElevenLabs and ship inside the app, so sessions play offline.
nonisolated enum SessionSound {
    /// Calm music for meditation, breath and stretching; a light beat for strength and cardio.
    static func music(for session: GuidedSession) -> String {
        switch session.category {
        case .guc, .kardiyo: "music-move"
        case .meditasyon, .nefes, .esneme: "music-calm"
        }
    }

    /// The spoken step, by its place in the timeline (the intro first, then the steps).
    static func voiceName(session: String, index: Int) -> String { "voice-\(session)-\(index)" }

    static func url(_ name: String, ext: String, in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: name, withExtension: ext)
    }

    /// Whether this session has spoken guidance.
    static func hasVoice(_ session: GuidedSession, in bundle: Bundle = .main) -> Bool {
        url(voiceName(session: session.id, index: 0), ext: "mp3", in: bundle) != nil
    }
}

/// Plays a session's music on a loop and speaks each step once, the music quieter while it does.
/// Mixes with the person's own audio, and both can be turned off from the session screen.
@Observable
final class SessionAudio {
    private(set) var musicOn: Bool
    private(set) var voiceOn: Bool

    private var music: AVAudioPlayer?
    private var voice: AVAudioPlayer?
    private var spoken: Set<Int> = []
    private var session: GuidedSession?

    static let musicVolume: Float = 0.35
    /// The music while a step is spoken.
    static let duckedVolume: Float = 0.12

    init(defaults: UserDefaults = .standard) {
        musicOn = defaults.object(forKey: "session.music") as? Bool ?? true
        voiceOn = defaults.object(forKey: "session.voice") as? Bool ?? true
    }

    func prepare(_ session: GuidedSession) {
        self.session = session
        spoken = []
        guard let url = SessionSound.url(SessionSound.music(for: session), ext: "m4a"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.numberOfLoops = -1
        player.volume = 0
        player.prepareToPlay()
        music = player
    }

    /// The session starts or continues.
    func play() {
        activate()
        guard musicOn, let music else { return }
        music.play()
        music.setVolume(voice?.isPlaying == true ? Self.duckedVolume : Self.musicVolume, fadeDuration: 1.2)
    }

    /// The session pauses: the music fades out, the voice stops.
    func pause() {
        voice?.stop()
        guard let music, music.isPlaying else { return }
        music.setVolume(0, fadeDuration: 0.6)
        Task { @MainActor [music] in
            try? await Task.sleep(for: .milliseconds(650))
            if music.volume == 0 { music.pause() }
        }
    }

    /// A new step started; speaks it if it has a recording and was not spoken yet.
    func stepChanged(to index: Int) {
        guard voiceOn, let session, !spoken.contains(index),
              let url = SessionSound.url(SessionSound.voiceName(session: session.id, index: index), ext: "mp3"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        spoken.insert(index)
        voice?.stop()
        voice = player
        if musicOn { music?.setVolume(Self.duckedVolume, fadeDuration: 0.4) }
        player.play()
        let length = player.duration
        Task { @MainActor [weak self, player] in
            try? await Task.sleep(for: .seconds(length + 0.3))
            guard let self, self.voice === player, self.musicOn, self.music?.isPlaying == true else { return }
            self.music?.setVolume(Self.musicVolume, fadeDuration: 1)
        }
    }

    func setMusic(_ on: Bool, playing: Bool) {
        musicOn = on
        UserDefaults.standard.set(on, forKey: "session.music")
        if on, playing { play() } else { music?.pause() }
    }

    func setVoice(_ on: Bool) {
        voiceOn = on
        UserDefaults.standard.set(on, forKey: "session.voice")
        if !on { voice?.stop() }
    }

    func stop() {
        music?.stop()
        voice?.stop()
        music = nil
        voice = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func activate() {
        let audio = AVAudioSession.sharedInstance()
        try? audio.setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers])
        try? audio.setActive(true)
    }
}
