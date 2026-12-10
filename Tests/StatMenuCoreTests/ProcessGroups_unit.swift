import Testing

@testable import StatMenuCore

@Test(
  """
  Input: a browser, one of its helpers nested in its own bundle inside the browser's, and two copies of a \
  command-line tool started from a shell that a terminal app launched. \
  Output: one browser group holding both processes with their CPU and memory summed, and one tool group \
  of two processes credited to the terminal. \
  Catches: taking the innermost bundle so helpers stay separate rows, or stopping the launcher search at the shell.
  """
)
func helpersJoinTheirAppAndToolsNameTheirLauncher() {
  let browser = "/Applications/Browser.app/Contents/MacOS/Browser"
  let helper = "/Applications/Browser.app/Contents/Helpers/Browser Helper.app/Contents/MacOS/Browser Helper"
  let terminal = "/Applications/Term.app/Contents/MacOS/Term"
  let rows = [
    ProcessRow(pid: 10, parent: 1, path: browser, cpuPercent: 5, memoryBytes: 100),
    ProcessRow(pid: 11, parent: 10, path: helper, cpuPercent: 40, memoryBytes: 300),
    ProcessRow(pid: 20, parent: 1, path: terminal, cpuPercent: 1, memoryBytes: 10),
    ProcessRow(pid: 21, parent: 20, path: "/bin/zsh", cpuPercent: 0, memoryBytes: 1),
    ProcessRow(pid: 22, parent: 21, path: "/usr/local/bin/node", cpuPercent: 30, memoryBytes: 50),
    ProcessRow(pid: 23, parent: 21, path: "node", cpuPercent: 20, memoryBytes: 70),
  ]

  let groups = groupProcesses(rows)

  let app = groups.first { $0.name == "Browser" }
  #expect(app?.count == 2)
  #expect(app?.cpuPercent == 45)
  #expect(app?.memoryBytes == 400)
  #expect(app?.bundlePath == "/Applications/Browser.app")

  let tool = groups.first { $0.name == "node" }
  #expect(tool?.count == 2)
  #expect(tool?.launcher == "Term")
  #expect(tool?.cpuPercent == 50)
}
