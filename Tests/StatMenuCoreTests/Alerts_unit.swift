import Testing

@testable import StatMenuCore

@Test(
  """
  Input: a CPU rule of 90% held for 60 seconds, fed 95% at 0, 30, 60 and 90 seconds, 50% at 100, then 95% at 110 and 170. \
  Output: it fires at 60 seconds and again at 170, and at no other reading. \
  Catches: alerting on the first spike, alerting again on every reading while still high, or never re-arming after recovery.
  """
)
func aRuleFiresOncePerSustainedBreach() {
  let rule = AlertRule(metric: .cpu, isEnabled: true, threshold: 90, sustainSeconds: 60)
  let readings: [(time: Double, value: Double)] = [
    (0, 95), (30, 95), (60, 95), (90, 95), (100, 50), (110, 95), (170, 95),
  ]
  var engine = AlertEngine()

  let firedAt = readings.filter { reading in
    !engine.evaluate([rule], readings: [.cpu: reading.value], at: reading.time).isEmpty
  }.map(\.time)

  #expect(firedAt == [60, 170])
}
