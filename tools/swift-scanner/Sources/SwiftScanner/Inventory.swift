/// The structural inventory of a Swift source tree. Conftest policies in `policy/swift/` read it.
struct Inventory: Codable {
  let language: String
  let root: String
  let files: [FileInventory]
}

struct FileInventory: Codable {
  /// Path relative to the scanned root.
  let path: String
  /// The SwiftPM target (`Sources/<Module>/…`) or, outside a package, the top-level folder.
  let module: String
  let isTest: Bool
  let lines: Int
  /// Lines holding at least one token: no blanks, no comment-only lines.
  let codeLines: Int
  /// `// codestructure:<tag>` comments: per-file opt-outs.
  let tags: [String]
  let imports: [String]
  let types: [TypeDecl]
  let funcs: [FuncDecl]
  let switches: [SwitchDecl]
  let mutableStatics: [MutableStatic]

  enum CodingKeys: String, CodingKey {
    case path, module, lines, tags, imports, types, funcs, switches
    case isTest = "is_test"
    case codeLines = "code_lines"
    case mutableStatics = "mutable_statics"
  }
}

/// A type declaration or an extension of one. Policies add extensions to their type by name.
struct TypeDecl: Codable {
  let name: String
  /// struct, class, enum, actor, protocol or extension.
  let kind: String
  let line: Int
  let codeLines: Int
  let storedProperties: Int
  let methods: Int

  enum CodingKeys: String, CodingKey {
    case name, kind, line, methods
    case codeLines = "code_lines"
    case storedProperties = "stored_properties"
  }
}

struct FuncDecl: Codable {
  let name: String
  /// The enclosing type or extension, empty at file scope.
  let owner: String
  let line: Int
  let codeLines: Int
  let params: Int
  /// Cognitive complexity (`BodyShape`): how hard the body is to read top to bottom.
  let cognitive: Int
  /// Deepest nesting of control-flow statements in the body.
  let nesting: Int
  /// The body is only a lookup-table `switch`: long, but read one line at a time.
  let isTable: Bool

  enum CodingKeys: String, CodingKey {
    case name, owner, line, params, cognitive, nesting
    case codeLines = "code_lines"
    case isTable = "is_table"
  }
}

struct SwitchDecl: Codable {
  let line: Int
  /// The function the switch is in, empty at file or type scope.
  let function: String
  let cases: [CaseBody]
}

struct CaseBody: Codable {
  let line: Int
  let label: String
  let codeLines: Int
  let statements: Int

  enum CodingKeys: String, CodingKey {
    case line, label, statements
    case codeLines = "code_lines"
  }
}

/// Shared mutable state: a file-scope `var` or a stored `static var`.
struct MutableStatic: Codable {
  let name: String
  let owner: String
  let line: Int
}
