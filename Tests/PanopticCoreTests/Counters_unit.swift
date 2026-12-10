import Testing

@testable import PanopticCore

@Test(
  """
  Input: 100 user ticks and 100 idle ticks elapse while the user counter wraps past its 32-bit limit. \
  Output: 50% user, 50% idle. \
  Catches: a checked subtraction that crashes the app, or a clamp that reports an idle machine.
  """
)
func loadSurvivesATickCounterWrap() {
  let previous = CPUTicks(user: UInt32.max - 49, system: 7, idle: 1000, nice: 0)
  let current = CPUTicks(user: 50, system: 7, idle: 1100, nice: 0)

  let load = cpuLoad(from: previous, to: current)

  #expect(load.user == 0.5)
  #expect(load.system == 0)
  #expect(load.idle == 0.5)
}

@Test(
  """
  Input: a byte counter that advances by 4000 over 2 seconds, then one that falls from 5000 to 1000. \
  Output: 2000 bytes per second, then 0. \
  Catches: an unsigned subtraction that crashes or reports an absurd rate when a disk or interface is reset.
  """
)
func rateIgnoresACounterThatWentBackwards() {
  #expect(counterRate(previous: 1000, current: 5000, seconds: 2) == 2000)
  #expect(counterRate(previous: 5000, current: 1000, seconds: 2) == 0)
}
