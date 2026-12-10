import AppKit
import PanopticCore
import SwiftUI

struct PaneView: View {
  @Environment(Navigator.self) private var navigator

  static let width: CGFloat = 320

  var body: some View {
    let route = Binding(get: { navigator.route }, set: { navigator.go(to: $0) })
    let entering: Edge = navigator.isDrillingIn ? .trailing : .leading
    let leaving: Edge = navigator.isDrillingIn ? .leading : .trailing
    ZStack(alignment: .top) {
      VStack(spacing: 8) {
        switch navigator.route {
        case .overview:
          OverviewView(route: route)
        case .detail(let module):
          PaneHeader(title: module.title, route: route)
          DetailView(module: module)
        case .settings:
          PaneHeader(title: "Settings", route: route)
          SettingsView()
        }
      }
      .padding(12)
      .frame(width: Self.width)
      .fixedSize(horizontal: false, vertical: true)
      .onGeometryChange(for: CGFloat.self) {
        $0.size.height
      } action: {
        navigator.pageHeight = $0
      }
      .id(navigator.route)
      .transition(
        .asymmetric(
          insertion: .move(edge: entering).combined(with: .opacity),
          removal: .move(edge: leaving).combined(with: .opacity)
        )
      )
    }
    .frame(width: Self.width, height: navigator.pageHeight, alignment: .top)
    .clipped()
  }
}

struct PaneHeader: View {
  var title: String
  @Binding var route: Route

  var body: some View {
    HStack {
      Button {
        route = .overview
      } label: {
        Label("Overview", systemImage: "chevron.left")
      }
      .buttonStyle(.plain)
      .foregroundStyle(.secondary)
      Spacer()
      Text(title).font(.headline)
    }
  }
}
