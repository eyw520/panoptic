import Foundation
import Observation
import PanopticCore

@MainActor
@Observable
final class SettingsStore {
  let url: URL
  var config: Config {
    didSet {
      guard config != oldValue else { return }
      try? ConfigFile.save(config, to: url)
    }
  }

  init(url: URL = ConfigFile.defaultURL) {
    self.url = url
    config = ConfigFile.load(from: url)
  }

  func reload() {
    config = ConfigFile.load(from: url)
  }
}
