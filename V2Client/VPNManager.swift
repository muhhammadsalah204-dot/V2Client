import Foundation
import NetworkExtension
import Combine

@MainActor
final class VPNManager: ObservableObject {
    @Published var isConnected = false
    @Published var statusText = "غير متصل"
    @Published var errorMessage: String?

    private var manager: NETunnelProviderManager?
    private var observer: NSObjectProtocol?

    private let tunnelBundleID = "com.v2client.app.PacketTunnel"

    init() {
        loadManager()
        observer = NotificationCenter.default.addObserver(
            forName: .NEVPNStatusDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.updateStatus()
            }
        }
    }

    deinit {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func loadManager() {
        NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
            Task { @MainActor in
                if let error {
                    self?.errorMessage = error.localizedDescription
                    return
                }
                self?.manager = managers?.first ?? NETunnelProviderManager()
                self?.updateStatus()
            }
        }
    }

    func connect(with config: VlessConfig) {
        errorMessage = nil
        let xrayJSON = ConfigParser.toXrayJSON(config)

        NETunnelProviderManager.loadAllFromPreferences { [weak self] managers, error in
            Task { @MainActor in
                guard let self else { return }
                if let error {
                    self.errorMessage = error.localizedDescription
                    return
                }

                let activeManager = managers?.first ?? NETunnelProviderManager()
                let proto = NETunnelProviderProtocol()
                proto.providerBundleIdentifier = self.tunnelBundleID
                proto.serverAddress = config.address
                proto.providerConfiguration = ["xrayConfig": xrayJSON]

                activeManager.protocolConfiguration = proto
                activeManager.localizedDescription = "V2Client VPN"
                activeManager.isEnabled = true

                activeManager.saveToPreferences { saveError in
                    Task { @MainActor in
                        if let saveError {
                            self.errorMessage = saveError.localizedDescription
                            return
                        }

                        activeManager.loadFromPreferences { loadError in
                            Task { @MainActor in
                                if let loadError {
                                    self.errorMessage = loadError.localizedDescription
                                    return
                                }
                                self.manager = activeManager
                                do {
                                    try activeManager.connection.startVPNTunnel()
                                } catch {
                                    self.errorMessage = error.localizedDescription
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    func disconnect() {
        manager?.connection.stopVPNTunnel()
    }

    private func updateStatus() {
        guard let status = manager?.connection.status else {
            isConnected = false
            statusText = "غير متصل"
            return
        }

        switch status {
        case .connected:
            isConnected = true
            statusText = "متصل"
        case .connecting:
            isConnected = false
            statusText = "جاري الاتصال..."
        case .disconnecting:
            isConnected = false
            statusText = "جاري الفصل..."
        case .reasserting:
            isConnected = false
            statusText = "إعادة اتصال..."
        case .disconnected, .invalid:
            isConnected = false
            statusText = "غير متصل"
        @unknown default:
            isConnected = false
            statusText = "غير معروف"
        }
    }
}
