import SwiftUI

struct ContentView: View {
    private static var awakeSessions = Set<ObjectIdentifier>()

    @Environment(\.scenePhase) private var phase
    @State private var session: Session?
    @State private var loadError: String?
    @State private var audio = TurnSounds()
    @State private var canRecover = false
    @State private var confirmingRecovery = false
    private let file = URL.applicationSupportDirectory.appending(path: "games.json")

    var body: some View {
        ZStack {
            Color.cream.ignoresSafeArea()
            GameDisplay(pause: pause) { split in
                if let session {
                    Table(session: session, split: split)
                        .environment(audio)
                        .onChange(of: session.active && phase == .active, initial: true) { _, keepAwake in
                            setKeepAwake(keepAwake, for: session)
                        }
                        .onDisappear {
                            setKeepAwake(false, for: session)
                        }
                        .overlay(alignment: .top) {
                            if let error = session.error {
                                Button(action: withHaptic { session.error = nil }) {
                                    Label(error, systemImage: "xmark.circle.fill")
                                        .padding().background(.thickMaterial, in: RoundedRectangle(cornerRadius: 18))
                                }
                                .padding()
                            }
                        }
                } else if let loadError {
                    ContentUnavailableView {
                        Label("Can’t open history", systemImage: "externaldrive.badge.exclamationmark")
                    } description: {
                        Text(confirmingRecovery
                             ? "The current file will be kept as a backup on this device. New history will start empty."
                             : loadError)
                    } actions: {
                        if confirmingRecovery {
                            Button("Cancel", action: withHaptic { confirmingRecovery = false })
                            Button("Keep Backup and Start Fresh", action: withHaptic(recover))
                        } else {
                            Button("Try Again", action: withHaptic(load))
                            if canRecover {
                                Button("Back Up and Start Fresh…", action: withHaptic { confirmingRecovery = true })
                            }
                        }
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .fontDesign(.rounded)
        .foregroundStyle(.ink)
        .tint(.seaGreen)
        .buttonStyle(.plain)
        .onAppear(perform: load)
        .onChange(of: phase) { _, value in
            if value != .active { pause() }
        }
        .onChange(of: session?.clock.running, initial: true) { _, running in
            if running == true {
                audio.send(.prepare)
            } else if let cue = session?.clock.cueAtPause, phase == .active {
                audio.send(.play(cue))
            } else if session?.clock.seconds != 0 {
                audio.send(.stop)
            }
        }
        .onChange(of: session?.clock.seconds == 0) { _, expired in
            if !expired && session?.clock.running == false { audio.send(.stop) }
        }
        .onDisappear(perform: pause)
        .task(id: session?.clock.nextTick) {
            guard let session, let next = session.clock.nextTick else { return }
            do { try await Task.sleep(until: next, clock: .continuous) }
            catch { return }
            if let cue = session.clock.tick() { audio.send(.play(cue)) }
        }
    }

    private func setKeepAwake(_ keepAwake: Bool, for session: Session) {
        let id = ObjectIdentifier(session)
        if keepAwake {
            Self.awakeSessions.insert(id)
        } else {
            Self.awakeSessions.remove(id)
        }
        UIApplication.shared.isIdleTimerDisabled = !Self.awakeSessions.isEmpty
    }

    private func load() {
        guard session == nil else { return }
        do {
            let book = try Scorebook(file: file)
            session = Session(book: book)
        } catch {
            canRecover = error is DecodingError || error is Scorebook.InvalidInput
            loadError = canRecover ? "The saved game file is damaged." : error.localizedDescription
        }
    }

    private func recover() {
        confirmingRecovery = false
        do {
            _ = try Scorebook.backUpDamagedFile(file)
            load()
        } catch {
            loadError = "Couldn’t preserve the original file. " + error.localizedDescription
        }
    }

    private func pause() {
        session?.clock.pause()
        audio.send(.stop)
    }
}
