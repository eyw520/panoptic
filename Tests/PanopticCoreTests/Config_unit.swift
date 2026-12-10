import Foundation
import Testing

@testable import PanopticCore

@Test(
  """
  Input: a config file that sets a 5 second refresh, lists the network module first with only its \
  menu bar flag, names a module this version does not know, and omits every other key. \
  Output: the refresh and the network settings are kept, network stays first, the unknown module is \
  dropped, and every known module is present exactly once. \
  Catches: strict decoding that throws on a missing key and silently resets the user's settings to defaults.
  """
)
func aPartialConfigKeepsWhatItSets() throws {
  let file = """
    {"refreshSeconds": 5, "modules": [{"id": "network", "showInMenuBar": true}, {"id": "gpu"}]}
    """

  let config = try JSONDecoder().decode(Config.self, from: Data(file.utf8))

  #expect(config.refreshSeconds == 5)
  #expect(config.modules.first == ModuleSettings(id: .network, showInPane: true, showInMenuBar: true))
  let known: [ModuleID] = [.battery, .cpu, .disk, .gpu, .memory, .network, .storage]
  #expect(config.modules.map(\.id).sorted { $0.rawValue < $1.rawValue } == known)
}
