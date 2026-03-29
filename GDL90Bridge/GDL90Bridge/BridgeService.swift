import Foundation
import Network
import Combine

/// Bridges GDL90 UDP data (port 4000) to a localhost WebSocket server (port 8765).
/// Aviation devices like Stratus and Sentry broadcast GDL90 over UDP on their WiFi network.
/// Web apps (PWAs) cannot access UDP, but can connect to WebSocket. This service bridges the gap.
final class BridgeService: ObservableObject {
    @Published var isRunning = false
    @Published var udpPacketsReceived: UInt64 = 0
    @Published var webSocketClients: Int = 0
    @Published var lastError: String?
    @Published var bytesForwarded: UInt64 = 0

    private var udpListener: NWListener?
    private var wsListener: NWListener?
    private var udpConnection: NWConnection?
    private var wsConnections: [NWConnection] = []
    private let udpPort: UInt16 = 4000
    private let wsPort: UInt16 = 8765
    private let queue = DispatchQueue(label: "com.gdl90bridge.network", qos: .userInteractive)

    func start() {
        guard !isRunning else { return }
        lastError = nil
        udpPacketsReceived = 0
        bytesForwarded = 0

        startUDPListener()
        startWebSocketServer()
        isRunning = true
    }

    func stop() {
        udpListener?.cancel()
        udpListener = nil
        udpConnection?.cancel()
        udpConnection = nil
        wsListener?.cancel()
        wsListener = nil
        for conn in wsConnections {
            conn.cancel()
        }
        wsConnections.removeAll()
        isRunning = false
        webSocketClients = 0
    }

    // MARK: - UDP Listener

    private func startUDPListener() {
        let params = NWParameters.udp
        params.allowLocalEndpointReuse = true
        params.requiredInterfaceType = .wifi

        do {
            udpListener = try NWListener(using: params, on: NWEndpoint.Port(rawValue: udpPort)!)
        } catch {
            lastError = "UDP listener failed: \(error.localizedDescription)"
            return
        }

        udpListener?.stateUpdateHandler = { [weak self] state in
            if case .failed(let error) = state {
                DispatchQueue.main.async {
                    self?.lastError = "UDP listener failed: \(error.localizedDescription)"
                    self?.stop()
                }
            }
        }

        udpListener?.newConnectionHandler = { [weak self] connection in
            guard let self = self else { return }
            // Cancel any previous UDP connection — each new sender replaces the old
            self.udpConnection?.cancel()
            self.udpConnection = connection

            connection.stateUpdateHandler = { [weak self] state in
                if case .failed = state {
                    connection.cancel()
                }
            }

            connection.start(queue: self.queue)
            self.receiveUDP(on: connection)
        }

        udpListener?.start(queue: queue)
    }

    private func receiveUDP(on connection: NWConnection) {
        connection.receiveMessage { [weak self] data, _, _, error in
            guard let self = self else { return }

            if let data = data, !data.isEmpty {
                DispatchQueue.main.async {
                    self.udpPacketsReceived += 1
                    self.bytesForwarded += UInt64(data.count)
                }
                self.broadcastToWebSockets(data)
            }

            if error == nil {
                self.receiveUDP(on: connection)
            }
        }
    }

    // MARK: - WebSocket Server

    private func startWebSocketServer() {
        let params = NWParameters.tcp
        let wsOptions = NWProtocolWebSocket.Options()
        params.defaultProtocolStack.applicationProtocols.insert(wsOptions, at: 0)
        // Only accept connections from localhost
        params.requiredLocalEndpoint = NWEndpoint.hostPort(
            host: NWEndpoint.Host("127.0.0.1"),
            port: NWEndpoint.Port(rawValue: wsPort)!
        )

        do {
            wsListener = try NWListener(using: params, on: NWEndpoint.Port(rawValue: wsPort)!)
        } catch {
            lastError = "WebSocket server failed: \(error.localizedDescription)"
            return
        }

        wsListener?.stateUpdateHandler = { [weak self] state in
            if case .failed(let error) = state {
                DispatchQueue.main.async {
                    self?.lastError = "WebSocket server failed: \(error.localizedDescription)"
                    self?.stop()
                }
            }
        }

        wsListener?.newConnectionHandler = { [weak self] connection in
            guard let self = self else { return }
            connection.start(queue: self.queue)
            self.wsConnections.append(connection)
            DispatchQueue.main.async {
                self.webSocketClients = self.wsConnections.count
            }

            connection.stateUpdateHandler = { [weak self] state in
                switch state {
                case .failed, .cancelled:
                    self?.removeWebSocketConnection(connection)
                default:
                    break
                }
            }

            // Drain incoming messages (we don't use them, but must read to keep the connection alive)
            self.drainWebSocket(connection)
        }

        wsListener?.start(queue: queue)
    }

    private func drainWebSocket(_ connection: NWConnection) {
        connection.receiveMessage { [weak self] _, _, _, error in
            if error != nil {
                self?.removeWebSocketConnection(connection)
                return
            }
            self?.drainWebSocket(connection)
        }
    }

    private func removeWebSocketConnection(_ connection: NWConnection) {
        connection.cancel()
        wsConnections.removeAll { $0 === connection }
        DispatchQueue.main.async {
            self.webSocketClients = self.wsConnections.count
        }
    }

    // MARK: - Broadcast

    private func broadcastToWebSockets(_ data: Data) {
        let metadata = NWProtocolWebSocket.Metadata(opcode: .binary)
        let context = NWConnection.ContentContext(
            identifier: "gdl90",
            metadata: [metadata]
        )

        for connection in wsConnections {
            connection.send(
                content: data,
                contentContext: context,
                isComplete: true,
                completion: .contentProcessed { [weak self] error in
                    if error != nil {
                        self?.removeWebSocketConnection(connection)
                    }
                }
            )
        }
    }
}
