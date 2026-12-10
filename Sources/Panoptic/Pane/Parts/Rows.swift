import SwiftUI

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
