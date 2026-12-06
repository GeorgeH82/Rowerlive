import SwiftUI

struct LiveView: View {
    @Environment(RowerConnection.self) private var connection

    private var m: RowerMetrics { connection.metrics }

    var body: some View {
        VStack(spacing: 16) {
            header

            // Big numbers: what you glance at mid-stroke.
            Grid(horizontalSpacing: 16, verticalSpacing: 16) {
                GridRow {
                    MetricTile(title: "Pace /500m", value: Format.pace(m.instantaneousPace),
                               detail: m.averagePace.map { "avg \(Format.pace($0))" }, emphasis: true)
                    MetricTile(title: "Stroke rate", value: Format.rate(m.strokeRate), unit: "spm",
                               detail: m.strokeCount.map { "\($0) strokes" }, emphasis: true)
                }
                GridRow {
                    MetricTile(title: "Distance", value: m.totalDistance.map { "\($0)" } ?? "--", unit: "m")
                    MetricTile(title: "Time", value: Format.time(m.elapsedTime),
                               detail: m.remainingTime.map { "\(Format.time($0)) left" })
                }
                GridRow {
                    MetricTile(title: "Power", value: m.instantaneousPower.map { "\($0)" } ?? "--", unit: "W",
                               detail: m.averagePower.map { "avg \($0) W" })
                    MetricTile(title: "Heart rate", value: connection.heartRate.map { "\($0)" } ?? "--", unit: "bpm",
                               detail: connection.heartRateName, tint: .red)
                }
            }

            footer
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }   // keep screen on while rowing
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(connection.rowerName ?? "Rower").font(.title2.bold())
                statusText.font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Reset") { connection.resetMetrics() }
                .buttonStyle(.bordered)
            Button("Disconnect", role: .destructive) { connection.disconnect() }
                .buttonStyle(.bordered)
        }
    }

    @ViewBuilder private var statusText: some View {
        switch connection.state {
        case .connecting: Text("Connecting… row a few strokes to wake the monitor")
        case .demo: Text("Demo mode, made-up numbers")
        default:
            TimelineView(.periodic(from: .now, by: 1)) { context in
                if let last = connection.lastUpdate, context.date.timeIntervalSince(last) < 5 {
                    Label("Live", systemImage: "dot.radiowaves.left.and.right").foregroundStyle(.green)
                } else {
                    Text("Connected, waiting for data. Start rowing.")
                }
            }
        }
    }

    @ViewBuilder private var footer: some View {
        HStack(spacing: 24) {
            if let kcal = m.totalEnergy { Text("\(kcal) kcal") }
            if let r = m.resistanceLevel { Text("Resistance \(r)") }
            if let avg = m.averageStrokeRate { Text("Avg rate \(Format.rate(avg))") }
            if let error = connection.lastError {
                Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.orange).lineLimit(2)
            }
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }
}

struct MetricTile: View {
    let title: String
    let value: String
    var unit: String? = nil
    var detail: String? = nil
    var emphasis = false
    var tint: Color = .teal

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .font(.system(size: emphasis ? 96 : 64, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
                    .contentTransition(.numericText())
                if let unit { Text(unit).font(.title2).foregroundStyle(.secondary) }
            }
            Text(detail ?? " ").font(.callout).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.07)))
        .animation(.default, value: value)
    }
}

enum Format {
    static func pace(_ seconds: Int?) -> String {
        guard let s = seconds, s > 0, s < 3600 else { return "--:--" }
        return String(format: "%d:%02d", s / 60, s % 60)
    }
    static func time(_ seconds: Int?) -> String {
        guard let s = seconds else { return "0:00" }
        return s >= 3600
            ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
            : String(format: "%d:%02d", s / 60, s % 60)
    }
    static func rate(_ spm: Double?) -> String {
        guard let spm else { return "--" }
        return spm.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int(spm))" : String(format: "%.1f", spm)
    }
}
