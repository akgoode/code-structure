import Foundation
import SwiftParser
import SwiftSyntax

/// Parse one file and take its inventory: types, functions, switches, shared mutable state.
func scanFile(_ source: SourceFile) throws -> FileInventory {
  let text = try String(contentsOf: source.url, encoding: .utf8)
  let tree = Parser.parse(source: text)
  let lines = LineMap(tree, file: source.relativePath)
  let visitor = DeclarationVisitor(lines: lines)
  visitor.walk(tree)
  return FileInventory(
    path: source.relativePath,
    module: source.module,
    isTest: source.isTest,
    lines: lines.total,
    codeLines: lines.codeLines(in: Syntax(tree)),
    tags: fileTags(text),
    imports: visitor.imports,
    types: visitor.types,
    funcs: visitor.funcs,
    switches: visitor.switches,
    mutableStatics: visitor.mutableStatics
  )
}

/// `// codestructure:<tag>` comments, the file's opt-outs from a rule.
func fileTags(_ text: String) -> [String] {
  let pattern = /\/\/\s*codestructure:([A-Za-z0-9_-]+)/
  return text.matches(of: pattern).map { String($0.output.1) }
}
