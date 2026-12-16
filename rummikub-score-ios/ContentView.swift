import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var phase
    @State private var session: Session?
    @State private var loadError: String?
    @State private var audio = TurnSounds()

    var body: some View {
        ZStack {
            Felt()
            if let session {
                GameDisplay(pause: pause) { tabletop in
                    Table(session: session, tabletop: tabletop)
                        .overlay(alignment: .top) {
                            if let error = session.error {
                                Button { session.error = nil } label: {
                                    Label(error, systemImage: "xmark.circle.fill")
                                        .padding().background(.thickMaterial, in: RoundedRectangle(cornerRadius: 18))
                                }
                                .padding()
                            }
                        }
                }
            } else if let loadError {
                ContentUnavailableView {
                    Label("Can’t open history", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text(loadError)
                } actions: {
                    Button("Try Again", action: load)
                }
            }
        }
        .fontDesign(.rounded)
        .foregroundStyle(.ivory)
        .tint(.mintLeaf)
        .buttonStyle(.plain)
        .onAppear(perform: load)
        .onChange(of: phase) { _, value in
            if value != .active { pause() }
        }
        .onChange(of: session?.clock.running, initial: true) { _, running in
            UIApplication.shared.isIdleTimerDisabled = running == true && phase == .active
            if running == true { Task { await audio.prepare() } }
            else if session?.clock.seconds != 0 { Task { await audio.stop() } }
        }
        .onDisappear(perform: pause)
        .task(id: session?.clock.nextTick) {
            guard let session, let next = session.clock.nextTick else { return }
            do { try await Task.sleep(until: next, clock: .continuous) }
            catch { return }
            if let cue = session.clock.tick() { await audio.play(cue) }
        }
    }

    private func load() {
        guard session == nil else { return }
        do {
            let book = try Scorebook(file: URL.applicationSupportDirectory.appending(path: "games.json"))
            session = Session(book: book)
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func pause() {
        session?.clock.pause()
        Task { await audio.stop() }
        UIApplication.shared.isIdleTimerDisabled = false
    }
}
