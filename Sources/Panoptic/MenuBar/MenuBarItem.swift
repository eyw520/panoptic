import PanopticCore

enum MenuBarChart: Sendable {
  case area([Double])
  case mirrored(above: [Double], below: [Double])
  case bar(Double)
}

struct MenuBarItem: Sendable {
  var caption: String
  var letter: String
  var form: MenuBarForm = .chart
  var chart: MenuBarChart?
  var level: Double = 0
  var values: [String] = []
  var widestValue = ""
  var figure = ""
  var widestFigure = ""
}
