import SwiftUI

struct ContentView: View {
    @StateObject private var vpn = VPNManager()
    @State private var uriInput = ""
    @State private var configs: [VlessConfig] = []
    @State private var selectedID: UUID?
    @State private var alertMessage: String?

    var selectedConfig: VlessConfig? {
        configs.first(where: { $0.id == selectedID }) ?? configs.first
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("إضافة رابط VLESS") {
                    TextField("vless://...", text: $uriInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("إضافة السيرفر") {
                        addConfig()
                    }
                }

                Section("السيرفرات") {
                    if configs.isEmpty {
                        Text("لا توجد سيرفرات بعد")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(configs) { cfg in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(cfg.remark).bold()
                                    Text("\(cfg.address):\(cfg.port)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if cfg.id == selectedConfig?.id {
                                    Image(systemName: "checkmark.circle.fill")
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                selectedID = cfg.id
                            }
                        }
                        .onDelete { idx in
                            configs.remove(atOffsets: idx)
                        }
                    }
                }

                Section("الاتصال") {
                    HStack {
                        Text("الحالة")
                        Spacer()
                        Text(vpn.statusText)
                            .foregroundStyle(vpn.isConnected ? .green : .secondary)
                    }

                    Button(vpn.isConnected ? "فصل" : "اتصال") {
                        if vpn.isConnected {
                            vpn.disconnect()
                        } else if let cfg = selectedConfig {
                            vpn.connect(with: cfg)
                        } else {
                            alertMessage = "أضف سيرفر أولاً"
                        }
                    }
                }
            }
            .navigationTitle("V2Client")
            .alert("تنبيه", isPresented: Binding(
                get: { alertMessage != nil || vpn.errorMessage != nil },
                set: { if !$0 { alertMessage = nil; vpn.errorMessage = nil } }
            )) {
                Button("حسناً", role: .cancel) {}
            } message: {
                Text(alertMessage ?? vpn.errorMessage ?? "")
            }
        }
    }

    private func addConfig() {
        do {
            let parsed = try ConfigParser.parseVless(uriInput)
            configs.append(parsed)
            selectedID = parsed.id
            uriInput = ""
        } catch {
            alertMessage = error.localizedDescription
        }
    }
}
