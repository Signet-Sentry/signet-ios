import Signet
import SwiftUI

/// One button: the sample server (samples/mobile-verification/server.mjs in the SDK download) starts a test verification,
/// presentVerification shows it, and the id that comes back is read on the server. The app never holds a Signet key and never decides
/// anything from what the page says.
struct ContentView: View {
    /// The sample server. localhost is this Mac, seen from the simulator.
    static let server = URL(string: "http://localhost:8787")!
    @State private var status = "Ready."
    @State private var busy = false

    var body: some View {
        VStack(spacing: 24) {
            Button("Verify my ID") { Task { await verify() } }.buttonStyle(.borderedProminent).disabled(busy)
            Text(status).multilineTextAlignment(.center).padding()
        }
        .padding()
    }

    private struct Started: Decodable { let id: String; let url: URL; let scheme: String; let ticket: String }
    private struct Outcome: Decodable { let id: String; let status: String; let decision: String? }

    @MainActor
    private func verify() async {
        busy = true
        defer { busy = false }
        do {
            status = "Starting…"
            var start = URLRequest(url: Self.server.appendingPathComponent("verification"))
            start.httpMethod = "POST"
            let started = try JSONDecoder().decode(Started.self, from: try await URLSession.shared.data(for: start).0)
            let id = try await presentVerification(started.url, callbackScheme: started.scheme)
            // The id that comes back is a hint anyone could send: it must be the one this app started.
            guard id == started.id else { status = "Came back with a verification this app did not start."; return }
            status = "Back with \(id). Asking the server…"
            var read = URLRequest(url: Self.server.appendingPathComponent("verification").appendingPathComponent(id))
            read.setValue(started.ticket, forHTTPHeaderField: "X-Sample-Ticket")
            let outcome = try JSONDecoder().decode(Outcome.self, from: try await URLSession.shared.data(for: read).0)
            status = "\(outcome.id): \(outcome.status), decision \(outcome.decision ?? "none yet")"
        } catch SignetVerificationError.cancelled {
            status = "Closed before it finished."
        } catch {
            status = "Not finished: \(error)"
        }
    }
}
