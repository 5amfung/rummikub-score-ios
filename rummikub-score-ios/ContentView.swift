import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var phase
    @State private var session: Session?
    @State private var loadError: String?
    @State private var closed = false
    @State private var audio = TurnAudio()

    var body: some View {
        ZStack {
            Felt()
            if closed {
                OpeningGuide()
            } else if let session {
                Table(session: session)
                    .overlay(alignment: .top) {
                        if let error = session.error {
                            Button { session.error = nil } label: {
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
        .onHingeChange { _, context in
            closed = context.hinge?.status == .closed
            if closed { pause() }
        }
        .onChange(of: phase) { _, value in
            if value != .active { pause() }
        }
        .onChange(of: session?.clock.running, initial: true) { _, running in
            UIApplication.shared.isIdleTimerDisabled = running == true && phase == .active && !closed
            if running == true { audio.prepare() }
            else if session?.clock.seconds != 0 { audio.stop() }
        }
        .onDisappear(perform: pause)
        .task(id: session?.clock.nextTick) {
            guard let session, let next = session.clock.nextTick else { return }
            do { try await Task.sleep(until: next, clock: .continuous) }
            catch { return }
            if let cue = session.clock.tick() { audio.play(cue) }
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
        audio.stop()
        UIApplication.shared.isIdleTimerDisabled = false
    }
}

private struct OpeningGuide: View {
    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "rectangle.split.1x2")
                .font(.system(size: 60, weight: .light))
                .foregroundStyle(.mintLeaf)
            Text("Open your Duo").font(.title.bold())
            Text("Partially open the device and place it on a table to use the inner display.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: 300)
        }
        .multilineTextAlignment(.center)
        .padding(24)
    }
}
