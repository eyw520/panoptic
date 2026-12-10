import PanopticCore
import SwiftUI
import UniformTypeIdentifiers

struct ModuleSettingsTab: View {
  @Environment(SettingsStore.self) private var settings
  @Environment(Navigator.self) private var navigator

  var body: some View {
    @Bindable var settings = settings
    HStack {
      Spacer()
      Text("Pane").frame(width: 40)
      Text("Chart").frame(width: 40)
      Text("Value").frame(width: 40)
    }
    .font(.caption2)
    .foregroundStyle(.secondary)
    .padding(.top, 6)
    ForEach($settings.config.modules) { $module in
      HStack {
        Image(systemName: "line.3.horizontal")
          .font(.caption)
          .foregroundStyle(.tertiary)
          .frame(width: 14, height: 20)
          .contentShape(Rectangle())
          .onDrag { dragItem(for: module.id) }
          .help("Drag to reorder")
        Menu {
          ForEach(TintName.allCases) { name in
            Button(name.rawValue.capitalized) { module.tint = name }
          }
          Divider()
          Button("Default") { module.tint = nil }
        } label: {
          Image(systemName: module.id.symbol).foregroundStyle(module.color)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .frame(width: 20)
        .help("Change colour")
        Text(module.id.title)
          .frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(Rectangle())
          .onDrag { dragItem(for: module.id) }
        Toggle(isOn: $module.showInPane) {}.accessibilityLabel("Show in pane").frame(width: 40)
        Toggle(isOn: $module.showInMenuBar) {}.accessibilityLabel("Chart in menu bar").frame(width: 40)
        Toggle(isOn: $module.showValue) {}.accessibilityLabel("Value in menu bar").frame(width: 40)
      }
      .toggleStyle(.drawnCheckbox)
      .font(.callout)
      .onDrop(of: [.text], delegate: ModuleDrop(target: module.id, settings: settings, navigator: navigator))
    }
    Text(
      "Drag a module to reorder it. Chart and Value control what the menu bar shows. Click an icon to change its colour."
    )
    .font(.caption2)
    .foregroundStyle(.secondary)
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func dragItem(for module: ModuleID) -> NSItemProvider {
    navigator.draggedModule = module
    return NSItemProvider(object: module.rawValue as NSString)
  }
}

// The order changes as the drag passes over each row, so the list shows the result before the drop.
private struct ModuleDrop: DropDelegate {
  var target: ModuleID
  var settings: SettingsStore
  var navigator: Navigator

  func dropEntered(info: DropInfo) {
    let modules = settings.config.modules
    guard let dragged = navigator.draggedModule, dragged != target,
      let from = modules.firstIndex(where: { $0.id == dragged }),
      let to = modules.firstIndex(where: { $0.id == target })
    else { return }
    withAnimation(.snappy(duration: 0.2)) {
      settings.config.modules.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
    }
  }

  func dropUpdated(info: DropInfo) -> DropProposal? {
    DropProposal(operation: .move)
  }

  func performDrop(info: DropInfo) -> Bool {
    navigator.draggedModule = nil
    return true
  }
}
