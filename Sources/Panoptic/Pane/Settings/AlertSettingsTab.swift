import PanopticCore
import SwiftUI

struct AlertSettingsTab: View {
  @Environment(SettingsStore.self) private var settings

  private static let sustainChoices: [Double] = [0, 30, 60, 120, 300, 600]

  var body: some View {
    @Bindable var settings = settings

    SectionTitle("Notify me when")
    ForEach($settings.config.alerts) { $rule in
      HStack {
        Toggle(
          rule.summary,
          isOn: Binding(
            get: { rule.isEnabled },
            set: { enabled in
              rule.isEnabled = enabled
              if enabled { Notifier.requestPermission() }
            }
          )
        )
        .toggleStyle(.drawnCheckbox)
        Spacer()
        Stepper("Threshold", value: $rule.threshold, in: AlertRule.thresholdRange, step: 5).labelsHidden()
      }
      .font(.callout)
      Picker("Held", selection: $rule.sustainSeconds) {
        ForEach(choices(including: rule.sustainSeconds), id: \.self) { seconds in
          Text(label(for: seconds)).tag(seconds)
        }
      }
      .font(.caption)
      .controlSize(.small)
      .padding(.leading, 20)
      .disabled(!rule.isEnabled)
    }

    Text(
      Notifier.isAvailable
        ? "Each alert fires once, then waits until the reading has recovered. The battery alert only fires on battery power."
        : "Notifications need the installed app: run `make install`."
    )
    .font(.caption2)
    .foregroundStyle(.secondary)
    .frame(maxWidth: .infinity, alignment: .leading)
    HStack {
      Button("Send a test notification") {
        Notifier.post(title: "Panoptic", body: "Alerts will look like this.")
      }
      .disabled(!Notifier.isAvailable)
      Spacer()
    }
    .font(.callout)
  }

  private func choices(including current: Double) -> [Double] {
    Self.sustainChoices.contains(current) ? Self.sustainChoices : (Self.sustainChoices + [current]).sorted()
  }

  private func label(for seconds: Double) -> String {
    var rule = AlertRule.defaults[0]
    rule.sustainSeconds = seconds
    return rule.sustainLabel
  }
}
