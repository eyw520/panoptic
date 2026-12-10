import SwiftUI

// The system checkbox is a full control built per instance; a page of twenty of them delays the page change by several frames, and a drawn one costs nothing to build.
struct DrawnCheckboxStyle: ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    Button {
      configuration.isOn.toggle()
    } label: {
      HStack(spacing: 6) {
        Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
          .foregroundStyle(configuration.isOn ? Color.accentColor : Color.secondary)
        configuration.label
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
  }
}

extension ToggleStyle where Self == DrawnCheckboxStyle {
  static var drawnCheckbox: DrawnCheckboxStyle { DrawnCheckboxStyle() }
}
