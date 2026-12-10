import StatMenuCore
import SwiftUI

extension ModuleID {
  var title: String {
    switch self {
    case .cpu: "CPU"
    case .memory: "Memory"
    case .disk: "Disk I/O"
    case .storage: "Storage"
    case .network: "Network"
    }
  }

  var symbol: String {
    switch self {
    case .cpu: "cpu"
    case .memory: "memorychip"
    case .disk: "arrow.up.arrow.down.circle"
    case .storage: "internaldrive"
    case .network: "network"
    }
  }

  var tint: Color {
    switch self {
    case .cpu: .blue
    case .memory: .green
    case .disk: .orange
    case .storage: .purple
    case .network: .teal
    }
  }
}

struct Sparkline: View {
  var values: [Double]
  var ceiling: Double?
  var tint: Color
  var filled = true

  var body: some View {
    GeometryReader { geometry in
      let top = max(ceiling ?? (values.max() ?? 0), .leastNonzeroMagnitude)
      let step = values.count > 1 ? geometry.size.width / CGFloat(values.count - 1) : 0
      let points = values.enumerated().map { index, value in
        CGPoint(
          x: CGFloat(index) * step,
          y: geometry.size.height * (1 - CGFloat(min(max(value / top, 0), 1)))
        )
      }
      if points.count > 1 {
        if filled {
          Path { path in
            let floor = geometry.size.height
            let left = CGPoint(x: points[0].x, y: floor)
            let right = CGPoint(x: points[points.count - 1].x, y: floor)
            path.addLines([left] + points + [right])
            path.closeSubpath()
          }
          .fill(tint.opacity(0.2))
        }
        Path { path in
          path.addLines(points)
        }
        .stroke(tint, style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
      }
    }
  }
}

struct ChartCard<Content: View>: View {
  @ViewBuilder var content: Content

  var body: some View {
    ZStack { content }
      .frame(height: 64)
      .padding(6)
      .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
  }
}

struct SectionTitle: View {
  var text: String

  init(_ text: String) {
    self.text = text
  }

  var body: some View {
    Text(text.uppercased())
      .font(.caption2.weight(.semibold))
      .foregroundStyle(.secondary)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.top, 6)
  }
}

struct StatRow: View {
  var label: String
  var value: String
  var tint: Color?

  var body: some View {
    HStack(spacing: 6) {
      if let tint {
        Circle().fill(tint).frame(width: 7, height: 7)
      }
      Text(label).foregroundStyle(.secondary)
      Spacer()
      Text(value).monospacedDigit()
    }
    .font(.callout)
  }
}

struct MeterBar: View {
  var segments: [(fraction: Double, tint: Color)]

  var body: some View {
    GeometryReader { geometry in
      HStack(spacing: 0) {
        ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
          Rectangle()
            .fill(segment.tint)
            .frame(width: geometry.size.width * CGFloat(min(max(segment.fraction, 0), 1)))
        }
        Spacer(minLength: 0)
      }
    }
    .frame(height: 8)
    .background(.quaternary)
    .clipShape(Capsule())
  }
}

struct ProcessList: View {
  enum Ranking {
    case cpu, memory
  }

  @Environment(Monitor.self) private var monitor
  var ranking: Ranking

  var body: some View {
    let count = monitor.settings.config.topProcessCount
    if count > 0 {
      VStack(spacing: 4) {
        SectionTitle("Top processes")
        let rows = ranked.prefix(count)
        if rows.isEmpty {
          Text("Reading…").font(.callout).foregroundStyle(.tertiary)
        }
        ForEach(rows) { row in
          StatRow(label: row.name, value: value(for: row))
            .lineLimit(1)
        }
      }
      .onAppear { monitor.processInterest += 1 }
      .onDisappear { monitor.processInterest -= 1 }
    }
  }

  private var ranked: [ProcessRow] {
    switch ranking {
    case .cpu: monitor.processes.sorted { $0.cpuPercent > $1.cpuPercent }
    case .memory: monitor.processes.sorted { $0.memoryBytes > $1.memoryBytes }
    }
  }

  private func value(for row: ProcessRow) -> String {
    switch ranking {
    case .cpu: String(format: "%.1f%%", row.cpuPercent)
    case .memory: formatBytes(row.memoryBytes, units: monitor.units)
    }
  }
}
