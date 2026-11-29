import Foundation

// swift-scanner <dir>: the structural inventory of every Swift file under <dir>, as JSON on stdout.
let args = CommandLine.arguments.dropFirst()
guard let target = args.first else {
  FileHandle.standardError.write(Data("usage: swift-scanner <dir>\n".utf8))
  exit(2)
}

do {
  let root = URL(fileURLWithPath: target).standardizedFileURL
  let sources = try discoverSources(under: root)
  let files = try sources.map { try scanFile($0) }
  try writeJSON(Inventory(language: "swift", root: root.path, files: files))
} catch {
  FileHandle.standardError.write(Data("swift-scanner: \(error)\n".utf8))
  exit(1)
}

func writeJSON(_ inventory: Inventory) throws {
  let encoder = JSONEncoder()
  encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
  FileHandle.standardOutput.write(try encoder.encode(inventory))
  FileHandle.standardOutput.write(Data("\n".utf8))
}
