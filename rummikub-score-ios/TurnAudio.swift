import AVFoundation

final class TurnAudio {
    private let voice = AVSpeechSynthesizer()
    private let warning = tone("Warning")
    private let buzzer = tone("Buzzer")

    private static func tone(_ name: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else { return nil }
        return try? AVAudioPlayer(contentsOf: url)
    }

    func prepare() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
        warning?.prepareToPlay()
        buzzer?.prepareToPlay()
    }

    func play(_ cue: TurnClock.Cue) {
        stop()
        switch cue {
        case .warning: warning?.play()
        case .buzzer: buzzer?.play()
        case .say(let number):
            let speech = AVSpeechUtterance(string: String(number))
            speech.voice = AVSpeechSynthesisVoice(language: "en-US")
            speech.rate = 0.52
            voice.speak(speech)
        }
    }

    func stop() {
        voice.stopSpeaking(at: .immediate)
        for tone in [warning, buzzer] {
            tone?.stop()
            tone?.currentTime = 0
        }
    }
}
