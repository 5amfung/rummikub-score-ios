import AVFoundation
import OSLog

final class TurnSounds {
    enum Command: Sendable {
        case prepare, play(TurnClock.Cue), stop
    }

    private let commands: AsyncStream<Command>.Continuation

    init() {
        let (stream, continuation) = AsyncStream<Command>.makeStream()
        commands = continuation
        Task { await SoundPlayer().run(stream) }
    }

    func send(_ command: Command) {
        commands.yield(command)
    }

    deinit { commands.finish() }
}

private actor SoundPlayer {
    private let log = Logger(subsystem: "TileScore", category: "TurnSounds")
    private var players: [TurnClock.Cue: AVAudioPlayer] = [:]
    private var current: AVAudioPlayer?

    func run(_ commands: AsyncStream<TurnSounds.Command>) async {
        for await command in commands {
            switch command {
            case .prepare:
                stop()
                prepare()
            case .play(let cue): play(cue)
            case .stop: stop()
            }
        }
    }

    private func prepare() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, options: .mixWithOthers)
            try session.setActive(true)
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

    private func play(_ cue: TurnClock.Cue) {
        stop()
        if players[cue] == nil { prepare() }
        guard let player = players[cue], player.play() else {
            log.error("Could not play \(cue.rawValue, privacy: .public)")
            return
        }
        current = player
        log.info("Playing \(cue.rawValue, privacy: .public)")
    }

    private func stop() {
        current?.stop()
        current?.currentTime = 0
        current = nil
    }
}
