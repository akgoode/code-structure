import SwiftSyntax

/// Walks a file once and records each declaration the policies judge.
final class DeclarationVisitor: SyntaxVisitor {
  private let lines: LineMap
  /// The type or extension we're inside, innermost last.
  private var owners: [String] = []
  /// The function we're inside, innermost last.
  private var functions: [String] = []

  private(set) var imports: [String] = []
  private(set) var types: [TypeDecl] = []
  private(set) var funcs: [FuncDecl] = []
  private(set) var switches: [SwitchDecl] = []
  private(set) var mutableStatics: [MutableStatic] = []

  init(lines: LineMap) {
    self.lines = lines
    super.init(viewMode: .sourceAccurate)
  }

  // MARK: Imports

  override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
    imports.append(node.path.trimmedDescription)
    return .skipChildren
  }

  // MARK: Types

  override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind { enterType(node.name.text, "struct", node, node.memberBlock) }
  override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind { enterType(node.name.text, "class", node, node.memberBlock) }
  override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind { enterType(node.name.text, "enum", node, node.memberBlock) }
  override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind { enterType(node.name.text, "actor", node, node.memberBlock) }
  override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind { enterType(node.name.text, "protocol", node, node.memberBlock) }
  override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
    enterType(node.extendedType.trimmedDescription, "extension", node, node.memberBlock)
  }

  override func visitPost(_ node: StructDeclSyntax) { owners.removeLast() }
  override func visitPost(_ node: ClassDeclSyntax) { owners.removeLast() }
  override func visitPost(_ node: EnumDeclSyntax) { owners.removeLast() }
  override func visitPost(_ node: ActorDeclSyntax) { owners.removeLast() }
  override func visitPost(_ node: ProtocolDeclSyntax) { owners.removeLast() }
  override func visitPost(_ node: ExtensionDeclSyntax) { owners.removeLast() }

  private func enterType(_ name: String, _ kind: String, _ node: some SyntaxProtocol, _ members: MemberBlockSyntax) -> SyntaxVisitorContinueKind {
    let qualified = owners.last.map { "\($0).\(name)" } ?? name
    let decls = members.members.map(\.decl)
    types.append(TypeDecl(
      name: qualified,
      kind: kind,
      line: lines.line(node),
      codeLines: lines.codeLines(in: node),
      storedProperties: decls.compactMap { $0.as(VariableDeclSyntax.self) }.filter { $0.isStored && !$0.isStatic }.count,
      methods: decls.filter { $0.is(FunctionDeclSyntax.self) }.count
    ))
    owners.append(qualified)
    return .visitChildren
  }

  // MARK: Functions

  override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
    enterFunction(node.name.text, node, params: node.signature.parameterClause.parameters.count, body: node.body)
  }
  override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
    enterFunction("init", node, params: node.signature.parameterClause.parameters.count, body: node.body)
  }
  override func visitPost(_ node: FunctionDeclSyntax) { leaveFunction(node.body) }
  override func visitPost(_ node: InitializerDeclSyntax) { leaveFunction(node.body) }

  /// A computed property or subscript body is a function too (`var body: some View { … }`).
  override func visit(_ node: AccessorBlockSyntax) -> SyntaxVisitorContinueKind {
    guard let name = accessorOwnerName(node) else { return .visitChildren }
    funcs.append(measure(name, node, params: 0, body: Syntax(node)))
    functions.append(name)
    return .visitChildren
  }
  override func visitPost(_ node: AccessorBlockSyntax) {
    if accessorOwnerName(node) != nil { functions.removeLast() }
  }

  private func enterFunction(_ name: String, _ node: some SyntaxProtocol, params: Int, body: CodeBlockSyntax?) -> SyntaxVisitorContinueKind {
    guard let body else { return .skipChildren }  // a protocol requirement
    funcs.append(measure(name, node, params: params, body: Syntax(body)))
    functions.append(name)
    return .visitChildren
  }

  private func leaveFunction(_ body: CodeBlockSyntax?) {
    if body != nil { functions.removeLast() }
  }

  private func measure(_ name: String, _ node: some SyntaxProtocol, params: Int, body: Syntax) -> FuncDecl {
    let shape = BodyShape.of(body, lines: lines)
    return FuncDecl(
      name: name,
      owner: owners.last ?? "",
      line: lines.line(node),
      codeLines: lines.codeLines(in: body),
      params: params,
      cognitive: shape.cognitive,
      nesting: shape.nesting,
      isTable: shape.isTable
    )
  }

  /// `var name` for a computed property's accessors, `subscript` for a subscript's; nil for
  /// property observers (`didSet`), which belong to a stored property.
  private func accessorOwnerName(_ node: AccessorBlockSyntax) -> String? {
    if case .accessors(let list) = node.accessors,
       list.allSatisfy({ ["willSet", "didSet"].contains($0.accessorSpecifier.text) }) { return nil }
    if let binding = node.parent?.as(PatternBindingSyntax.self) {
      return "var " + binding.pattern.trimmedDescription
    }
    if node.parent?.is(SubscriptDeclSyntax.self) == true { return "subscript" }
    return nil
  }

  // MARK: Switches

  override func visit(_ node: SwitchExprSyntax) -> SyntaxVisitorContinueKind {
    let cases = node.cases.compactMap { $0.as(SwitchCaseSyntax.self) }.map { c in
      CaseBody(
        line: lines.line(c),
        label: String(c.label.trimmedDescription.prefix(60)),
        codeLines: c.statements.isEmpty ? 0 : lines.codeLines(in: c.statements),
        statements: c.statements.count
      )
    }
    switches.append(SwitchDecl(line: lines.line(node), function: functions.last ?? "", cases: cases))
    return .visitChildren
  }

  // MARK: Shared mutable state

  override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
    guard node.bindingSpecifier.tokenKind == .keyword(.var), node.isStored else { return .visitChildren }
    let atFileScope = owners.isEmpty && functions.isEmpty && node.parent?.parent?.parent?.is(SourceFileSyntax.self) == true
    guard atFileScope || (node.isStatic && functions.isEmpty) else { return .visitChildren }
    for binding in node.bindings {
      mutableStatics.append(MutableStatic(name: binding.pattern.trimmedDescription, owner: owners.last ?? "", line: lines.line(node)))
    }
    return .visitChildren
  }
}

extension VariableDeclSyntax {
  var isStatic: Bool {
    modifiers.contains { ["static", "class"].contains($0.name.text) }
  }

  /// Holds a value, rather than computing one: no accessors, or only observers.
  var isStored: Bool {
    bindings.allSatisfy { binding in
      guard let block = binding.accessorBlock else { return true }
      guard case .accessors(let list) = block.accessors else { return false }
      return list.allSatisfy { ["willSet", "didSet"].contains($0.accessorSpecifier.text) }
    }
  }
}
