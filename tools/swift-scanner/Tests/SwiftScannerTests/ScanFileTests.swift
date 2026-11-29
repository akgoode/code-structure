import Foundation
import Testing
@testable import swift_scanner

/// Scan `source` as if it were `name` in a temporary tree.
private func scan(_ source: String, name: String = "Sources/App/File.swift") throws -> FileInventory {
  let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  let url = root.appendingPathComponent(name)
  try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
  try source.write(to: url, atomically: true, encoding: .utf8)
  defer { try? FileManager.default.removeItem(at: root) }
  let file = try #require(try discoverSources(under: root).first)
  return try scanFile(file)
}

private func function(_ inv: FileInventory, _ name: String) throws -> FuncDecl {
  try #require(inv.funcs.first { $0.name == name })
}

@Test func commentsAndBlankLinesAreNotCode() throws {
  let inv = try scan("""
    /// Doc comment.
    func f() {
      // a comment

      let a = 1
      _ = a
    }
    """)
  #expect(try function(inv, "f").codeLines == 4)
  #expect(inv.codeLines == 4)
}

@Test func nestingCostsMoreThanASequence() throws {
  let inv = try scan("""
    func flat(_ a: Bool, _ b: Bool) {
      if a { print(1) }
      if b { print(2) }
    }
    func nested(_ a: Bool, _ b: Bool) {
      if a {
        if b { print(2) }
      }
    }
    """)
  #expect(try function(inv, "flat").cognitive == 2)
  #expect(try function(inv, "nested").cognitive == 3)
  #expect(try function(inv, "nested").nesting == 2)
}

@Test func aLookupSwitchIsATableAndCostsOnce() throws {
  let inv = try scan("""
    enum K { case a, b, c, d }
    func size(_ k: K) -> Int {
      switch k {
      case .a: return 1
      case .b: return 2
      case .c: return 3
      case .d: return 4
      }
    }
    """)
  let f = try function(inv, "size")
  #expect(f.isTable)
  #expect(f.cognitive == 1)
}

@Test func logicalOperatorsCostPerChangeOfOperator() throws {
  let inv = try scan("""
    func same(_ a: Bool, _ b: Bool, _ c: Bool) -> Bool { a && b && c }
    func mixed(_ a: Bool, _ b: Bool, _ c: Bool) -> Bool { a && b || c }
    """)
  #expect(try function(inv, "same").cognitive == 1)
  #expect(try function(inv, "mixed").cognitive == 2)
}

@Test func onlyStoredPropertiesCountAsState() throws {
  let inv = try scan("""
    struct S {
      var a = 1
      let b: Int
      var c: Int { a + b }
      var d = 0 { didSet { print(d) } }
      static var shared = 0
      func m() {}
    }
    extension S { func n() {} }
    """)
  let s = try #require(inv.types.first { $0.name == "S" && $0.kind == "struct" })
  #expect(s.storedProperties == 3)
  #expect(s.methods == 1)
  #expect(inv.types.contains { $0.name == "S" && $0.kind == "extension" && $0.methods == 1 })
}

@Test func sharedMutableStateIsFileVarsAndStaticVars() throws {
  let inv = try scan("""
    var counter = 0
    let fixed = 1
    enum Cache {
      static var hits = 0
      static let limit = 10
      static var computed: Int { 1 }
    }
    func f() { var local = 0; local += 1 }
    """)
  #expect(inv.mutableStatics.map(\.name).sorted() == ["counter", "hits"])
}

@Test func nestedTypesAreQualifiedOnce() throws {
  let inv = try scan("""
    struct Outer { struct Inner { struct Leaf {} } }
    """)
  #expect(inv.types.map(\.name) == ["Outer", "Outer.Inner", "Outer.Inner.Leaf"])
}

@Test func testTargetsAreMarkedAndModulesNamed() throws {
  let inv = try scan("func t() {}", name: "Packages/Core/Tests/CoreTests/ThingTests.swift")
  #expect(inv.isTest)
  #expect(inv.module == "CoreTests")
}

@Test func fileTagsAreRead() {
  #expect(fileTags("// codestructure:skip-swift-file-001 generated\nlet x = 1") == ["skip-swift-file-001"])
}
