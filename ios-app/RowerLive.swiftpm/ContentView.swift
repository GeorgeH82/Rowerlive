import SwiftUI

struct ContentView: View {
    @Environment(RowerConnection.self) private var connection

    var body: some View {
        switch connection.state {
        case .connected, .connecting, .demo:
            LiveView()
        default:
            ConnectView()
        }
    }
}

// MARK: - Connect screen

struct ConnectView: View {
    @Environment(RowerConnection.self) private var connection

    var body: some View {
        @Bindable var connection = connection
        NavigationStack {
            List {
                Section {
                    statusRow
                    if let error = connection.lastError {
                        Label(error, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }

                Section {
                    if connection.visibleDevices.isEmpty {
                        Text(connection.state == .scanning
                             ? "Looking for rowers… Start rowing for a few strokes to wake the monitor."
                             : "Tap Scan to look for your rower.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(connection.visibleDevices) { device in
                        Button { connection.connect(device) } label: {
                            DeviceRow(device: device)
                        }
                    }
                } header: {
                    Text("Nearby devices")
                } footer: {
                    Toggle("Show all Bluetooth devices", isOn: $connection.showAllDevices)
                        .font(.footnote)
                        .padding(.top, 8)
                }

                Section {
                    Button {
                        connection.startDemo()
                    } label: {
                        Label("Try demo mode (no rower needed)", systemImage: "play.circle")
                    }
                }
            }
            .navigationTitle("RowerLive")
            .toolbar {
                if connection.state == .scanning {
                    Button("Stop") { connection.stopScan() }
                } else {
                    Button("Scan") { connection.startScan() }
                        .disabled(connection.state == .bluetoothOff || connection.state == .unauthorized)
                }
            }
            .onAppear { connection.startScan() }
        }
    }

    @ViewBuilder private var statusRow: some View {
        switch connection.state {
        case .bluetoothOff:
            Label("Bluetooth is off. Turn it on in Control Center.", systemImage: "bolt.horizontal.circle")
        case .unauthorized:
            Label("Bluetooth access is off for RowerLive. Allow it in Settings > Privacy > Bluetooth.", systemImage: "lock")
        case .scanning:
            HStack { ProgressView(); Text("Scanning…").padding(.leading, 8) }
        default:
            Label("Ready", systemImage: "checkmark.circle")
        }
    }
}

struct DeviceRow: View {
    let device: DiscoveredDevice

    var body: some View {
        HStack {
            Image(systemName: device.advertisesRower ? "figure.rower"
                  : device.advertisesHeartRate ? "heart.fill" : "dot.radiowaves.left.and.right")
                .frame(width: 30)
                .foregroundStyle(device.advertisesRower ? .teal : device.advertisesHeartRate ? .red : .secondary)
            VStack(alignment: .leading) {
                Text(device.name).font(.headline).foregroundStyle(.primary)
                Text(device.advertisesRower ? "Fitness machine (FTMS)"
                     : device.advertisesHeartRate ? "Heart rate monitor" : "Unknown device")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            SignalBars(rssi: device.rssi)
        }
    }
}

struct SignalBars: View {
    let rssi: Int
    var level: Int { rssi > -60 ? 3 : rssi > -75 ? 2 : 1 }

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(1...3, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1)
                    .fill(i <= level ? Color.primary : Color.secondary.opacity(0.3))
                    .frame(width: 4, height: CGFloat(4 + i * 4))
            }
        }
    }
}
