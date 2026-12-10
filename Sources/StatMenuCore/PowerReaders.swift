import Foundation
import IOKit

private func properties(of entry: io_registry_entry_t) -> [String: Any] {
  var unmanaged: Unmanaged<CFMutableDictionary>?
  guard IORegistryEntryCreateCFProperties(entry, &unmanaged, kCFAllocatorDefault, 0) == KERN_SUCCESS else { return [:] }
  return unmanaged?.takeRetainedValue() as? [String: Any] ?? [:]
}

private func services(matching className: String) -> [[String: Any]] {
  var iterator: io_iterator_t = 0
  guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(className), &iterator) == KERN_SUCCESS
  else { return [] }
  defer { IOObjectRelease(iterator) }
  var found: [[String: Any]] = []
  while true {
    let entry = IOIteratorNext(iterator)
    guard entry != 0 else { break }
    found.append(properties(of: entry))
    IOObjectRelease(entry)
  }
  return found
}

private func number(_ value: Any?) -> Double? {
  (value as? NSNumber)?.doubleValue
}

func readGPU() -> GPUSnapshot? {
  for accelerator in services(matching: "IOAccelerator") {
    guard let statistics = accelerator["PerformanceStatistics"] as? [String: Any],
      let utilization = number(statistics["Device Utilization %"])
    else { continue }
    return GPUSnapshot(
      name: accelerator["model"] as? String ?? "GPU",
      utilization: utilization / 100,
      renderer: (number(statistics["Renderer Utilization %"]) ?? 0) / 100,
      tiler: (number(statistics["Tiler Utilization %"]) ?? 0) / 100,
      memoryInUse: UInt64(number(statistics["In use system memory"]) ?? 0),
      memoryAllocated: UInt64(number(statistics["Alloc system memory"]) ?? 0)
    )
  }
  return nil
}

func readBattery() -> BatterySnapshot? {
  guard let battery = services(matching: "AppleSmartBattery").first,
    let current = number(battery["CurrentCapacity"]),
    let maximum = number(battery["MaxCapacity"]), maximum > 0
  else { return nil }

  // The registry reports 65535 minutes while the system is still estimating.
  let minutes = (battery["TimeRemaining"] as? NSNumber)?.intValue
  let milliamps = Double((battery["Amperage"] as? NSNumber)?.int64Value ?? 0)
  let millivolts = number(battery["Voltage"]) ?? 0
  let detail = battery["BatteryData"] as? [String: Any] ?? [:]
  let rawMaximum = number(battery["AppleRawMaxCapacity"] ?? detail["AppleRawMaxCapacity"])
  let design = number(battery["DesignCapacity"] ?? detail["DesignCapacity"])

  return BatterySnapshot(
    level: current / maximum,
    isCharging: battery["IsCharging"] as? Bool ?? false,
    isPluggedIn: battery["ExternalConnected"] as? Bool ?? false,
    minutesRemaining: minutes.flatMap { $0 > 0 && $0 < 65535 ? $0 : nil },
    cycleCount: (battery["CycleCount"] as? NSNumber)?.intValue ?? 0,
    health: rawMaximum.flatMap { raw in design.flatMap { $0 > 0 ? min(raw / $0, 1) : nil } },
    watts: milliamps * millivolts / 1_000_000,
    devices: readDeviceBatteries()
  )
}

private func readDeviceBatteries() -> [DeviceBattery] {
  var devices: [DeviceBattery] = []
  for service in services(matching: "AppleDeviceManagementHIDEventService") {
    guard let percent = number(service["BatteryPercent"]) else { continue }
    let name = service["Product"] as? String ?? "Bluetooth device"
    if !devices.contains(where: { $0.name == name }) {
      devices.append(DeviceBattery(name: name, level: percent / 100))
    }
  }
  return devices
}
