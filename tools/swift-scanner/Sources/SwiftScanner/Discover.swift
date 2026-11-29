import Foundation

/// A Swift file to scan, with where it sits in the tree.
struct SourceFile {
  let url: URL
  let relativePath: String
  let module: String
  let isTest: Bool
}

/// Folders that hold build output or vendored code, never the project's own source.
private let skippedFolders: Set<String> = [".build", "build", "DerivedData", "Pods", "Carthage", "node_modules", "vendor"]

/// Every `.swift` file under `root` except build output, vendored code and hidden folders,
/// sorted by path so the inventory is stable.
func discoverSources(under root: URL) throws -> [SourceFile] {
  guard let walker = FileManager.default.enumerator(
    at: root, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey], options: [.skipsHiddenFiles]
  ) else { throw ScanError.unreadable(root.path) }

  var found: [SourceFile] = []
  for case let url as URL in walker {
    let kind = try url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
    // A symlinked file is scanned where it really lives, not twice.
    if kind.isSymbolicLink == true { continue }
    if kind.isDirectory == true {
      if skippedFolders.contains(url.lastPathComponent) { walker.skipDescendants() }
      continue
    }
    guard url.pathExtension == "swift", url.lastPathComponent != "Package.swift" else { continue }
    found.append(describe(url, under: root))
  }
  return found.sorted { $0.relativePath < $1.relativePath }
}

private func describe(_ url: URL, under root: URL) -> SourceFile {
  let relative = String(url.standardizedFileURL.path.dropFirst(root.path.count + 1))
  let parts = relative.split(separator: "/").map(String.init)
  return SourceFile(url: url, relativePath: relative, module: module(of: parts), isTest: isTest(parts))
}

/// `…/Sources/<Module>/…` or `…/Tests/<Module>/…` is a SwiftPM target; otherwise the top folder.
private func module(of parts: [String]) -> String {
  if let i = parts.lastIndex(where: { $0 == "Sources" || $0 == "Tests" }), i + 2 < parts.count {
    return parts[i + 1]
  }
  return parts.count > 1 ? parts[0] : ""
}

private func isTest(_ parts: [String]) -> Bool {
  parts.dropLast().contains { $0 == "Tests" || $0.hasSuffix("Tests") || $0.hasSuffix("UITests") }
    || parts.last.map { $0.hasSuffix("Tests.swift") || $0.hasSuffix("Test.swift") } == true
}

enum ScanError: Error, CustomStringConvertible {
  case unreadable(String)

  var description: String {
    switch self {
    case .unreadable(let path): "cannot read \(path)"
    }
  }
}
