import SwiftUI

struct ContentView: View {
    @ObservedObject var bridge: BridgeService

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            // Status icon
            Image(systemName: bridge.isRunning ? "antenna.radiowaves.left.and.right" : "antenna.radiowaves.left.and.right.slash")
                .font(.system(size: 64))
                .foregroundColor(bridge.isRunning ? .green : .secondary)
                .animation(.easeInOut, value: bridge.isRunning)

            Text("GDL90 Bridge")
                .font(.largeTitle)
                .fontWeight(.bold)

            Text("UDP :4000 → WebSocket :8765")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .monospaced()

            // Stats
            if bridge.isRunning {
                VStack(spacing: 12) {
                    StatRow(label: "UDP Packets", value: "\(bridge.udpPacketsReceived)")
                    StatRow(label: "Bytes Forwarded", value: formatBytes(bridge.bytesForwarded))
                    StatRow(label: "WebSocket Clients", value: "\(bridge.webSocketClients)")
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(12)
                .padding(.horizontal)
            }

            // Error
            if let error = bridge.lastError {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding(.horizontal)
            }

            Spacer()

            // Start/Stop button
            Button(action: {
                if bridge.isRunning {
                    bridge.stop()
                } else {
                    bridge.start()
                }
            }) {
                Text(bridge.isRunning ? "Stop Bridge" : "Start Bridge")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(bridge.isRunning ? Color.red : Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 32)

            Text("Connect to your Stratus/Sentry WiFi, start the bridge,\nthen open your web app.")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.bottom)
        }
    }

    private func formatBytes(_ bytes: UInt64) -> String {
        if bytes < 1024 { return "\(bytes) B" }
        if bytes < 1024 * 1024 { return String(format: "%.1f KB", Double(bytes) / 1024) }
        return String(format: "%.1f MB", Double(bytes) / (1024 * 1024))
    }
}

struct StatRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
                .monospaced()
        }
    }
}
