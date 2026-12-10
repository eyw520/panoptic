import Foundation
import Testing

@testable import StatMenuCore

@Test(
  """
  Input: readings of 10 and 30 inside one minute, 50 in the next minute, and 90 two hours before them. \
  Output: the last-hour series is [20, 50], oldest first. \
  Catches: a minute that keeps its last reading instead of the average, or a range that lets older readings in.
  """
)
func theHourRangeAveragesEachMinuteAndExcludesOlderOnes() {
  let start = Date(timeIntervalSince1970: 1_700_000_040)
  var store = HistoryStore()
  store.record(90, series: "cpu", at: start.addingTimeInterval(-7200))
  store.record(10, series: "cpu", at: start)
  store.record(30, series: "cpu", at: start.addingTimeInterval(20))
  store.record(50, series: "cpu", at: start.addingTimeInterval(70))

  let values = store.values(series: "cpu", range: .hour, now: start.addingTimeInterval(80))

  #expect(values == [20, 50])
}
