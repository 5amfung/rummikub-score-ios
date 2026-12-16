import AVFoundation
import OSLog

actor TurnSounds {
    private let log = Logger(subsystem: "TileScore", category: "TurnSounds")
    private var players: [TurnClock.Cue: AVAudioPlayer] = [:]
    private var current: AVAudioPlayer?

    func prepare() {
        stop()
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, options: .mixWithOthers)
            for cue in TurnClock.Cue.allCases {
                if players[cue] == nil, let url = Bundle.main.url(forResource: cue.rawValue, withExtension: "wav") {
                    players[cue] = try AVAudioPlayer(contentsOf: url)
                }
                players[cue]?.prepareToPlay()
            }
        } catch {
            log.error("Could not prepare turn sounds: \(error.localizedDescription)")
        }
    }

    func play(_ cue: TurnClock.Cue) {
        stop()
        guard let player = players[cue], player.play() else {
            log.error("Could not play \(cue.rawValue, privacy: .public)")
            return
        }
        current = player
        log.info("Playing \(cue.rawValue, privacy: .public)")
    }

    func stop() {
        current?.stop()
        current?.currentTime = 0
        current = nil
    }
}
