import Foundation
import StatMenuCore

@main
enum Entry {
  @MainActor
  static func main() {
    if CommandLine.arguments.contains("--snapshot") {
      printSnapshot()
    } else {
      StatMenuApp.main()
    }
  }

  // Rates need two readings, so the snapshot waits one second between them.
  private static func printSnapshot() {
    let sampler = SystemSampler()
    _ = sampler.sample()
    Thread.sleep(forTimeInterval: 1)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    guard let data = try? encoder.encode(sampler.sample()) else { exit(1) }
    print(String(decoding: data, as: UTF8.self))
  }
}
