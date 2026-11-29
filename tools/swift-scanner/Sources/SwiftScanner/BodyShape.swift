import SwiftSyntax

/// How hard a function body is to follow. Nested functions are left out; they're measured on
/// their own.
///
/// `cognitive` is cognitive complexity: each break in the straight-line reading (if, else,
/// switch, loop, catch, ternary, a run of `&&`/`||`) costs 1, plus 1 for every level it's nested
/// in. A `switch` costs once however many cases it has, so a lookup table stays cheap while
/// nested branching gets expensive.
struct BodyShape {
  let cognitive: Int
  let nesting: Int
  /// The body is a lookup table: nothing but a `switch` whose cases are one-liners (or tables).
  let isTable: Bool

  static func of(_ body: Syntax, lines: LineMap) -> BodyShape {
    let walker = ShapeWalker(viewMode: .sourceAccurate)
    walker.walk(body)
    return BodyShape(cognitive: walker.cost, nesting: walker.deepest, isTable: isTable(body, lines: lines))
  }

  private static func isTable(_ body: Syntax, lines: LineMap) -> Bool {
    guard let only = singleStatement(body) else { return false }
    return isTableSwitch(only, lines: lines)
  }

  private static func singleStatement(_ body: Syntax) -> Syntax? {
    let items: CodeBlockItemListSyntax?
    if let block = body.as(CodeBlockSyntax.self) {
      items = block.statements
    } else if let accessors = body.as(AccessorBlockSyntax.self), case .getter(let getter) = accessors.accessors {
      items = getter
    } else {
      items = nil
    }
    guard let items, items.count == 1, let item = items.first else { return nil }
    return Syntax(item.item)
  }

  private static func isTableSwitch(_ node: Syntax, lines: LineMap) -> Bool {
    let unwrapped = node.as(ReturnStmtSyntax.self)?.expression.map(Syntax.init)
      ?? node.as(ExpressionStmtSyntax.self).map { Syntax($0.expression) }
      ?? node
    guard let s = unwrapped.as(SwitchExprSyntax.self) else { return false }
    return s.cases.allSatisfy { element in
      guard let c = element.as(SwitchCaseSyntax.self) else { return false }
      if c.statements.count == 1, let only = c.statements.first, isTableSwitch(Syntax(only.item), lines: lines) { return true }
      return c.statements.count <= 1 && (c.statements.isEmpty || lines.codeLines(in: c.statements) <= 2)
    }
  }
}

private final class ShapeWalker: SyntaxVisitor {
  private(set) var cost = 0
  private(set) var deepest = 0
  private var depth = 0

  // Nested declarations are their own functions.
  override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }
  override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind { .skipChildren }

  override func visit(_ node: IfExprSyntax) -> SyntaxVisitorContinueKind {
    if isElseIf(node) {
      cost += 1  // `else if` continues the chain at the same depth
    } else {
      structure()
    }
    // A plain `else` is one more path to read.
    if let other = node.elseBody, case .codeBlock = other { cost += 1 }
    return .visitChildren
  }
  override func visitPost(_ node: IfExprSyntax) { if !isElseIf(node) { leave() } }

  override func visit(_ node: GuardStmtSyntax) -> SyntaxVisitorContinueKind { cost += 1; return .visitChildren }

  override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind { structure(); return .visitChildren }
  override func visitPost(_ node: ForStmtSyntax) { leave() }
  override func visit(_ node: WhileStmtSyntax) -> SyntaxVisitorContinueKind { structure(); return .visitChildren }
  override func visitPost(_ node: WhileStmtSyntax) { leave() }
  override func visit(_ node: RepeatStmtSyntax) -> SyntaxVisitorContinueKind { structure(); return .visitChildren }
  override func visitPost(_ node: RepeatStmtSyntax) { leave() }
  override func visit(_ node: SwitchExprSyntax) -> SyntaxVisitorContinueKind { structure(); return .visitChildren }
  override func visitPost(_ node: SwitchExprSyntax) { leave() }
  override func visit(_ node: CatchClauseSyntax) -> SyntaxVisitorContinueKind { structure(); return .visitChildren }
  override func visitPost(_ node: CatchClauseSyntax) { leave() }

  // A closure is read as a nested block, but isn't a branch on its own.
  override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind { depth += 1; return .visitChildren }
  override func visitPost(_ node: ClosureExprSyntax) { depth -= 1 }

  override func visit(_ node: TernaryExprSyntax) -> SyntaxVisitorContinueKind { cost += 1 + depth; return .visitChildren }
  // Unfolded (raw parse) form of `a ? b : c`.
  override func visit(_ node: UnresolvedTernaryExprSyntax) -> SyntaxVisitorContinueKind { cost += 1 + depth; return .visitChildren }

  /// `a && b && c` costs 1; `a && b || c` costs 2: each switch between operators is a new idea.
  override func visit(_ node: SequenceExprSyntax) -> SyntaxVisitorContinueKind {
    var last: String?
    for element in node.elements {
      guard let op = element.as(BinaryOperatorExprSyntax.self)?.operator.text, op == "&&" || op == "||" else {
        if element.is(BinaryOperatorExprSyntax.self) { last = nil }
        continue
      }
      if op != last { cost += 1 }
      last = op
    }
    return .visitChildren
  }

  /// A branching statement: 1, plus 1 per level it's nested in; what's inside it is one level deeper.
  private func structure() {
    cost += 1 + depth
    depth += 1
    deepest = max(deepest, controlDepth + 1)
    controlDepth += 1
  }
  private func leave() { depth -= 1; controlDepth -= 1 }

  /// Depth counting only control flow (not closures), for the nesting metric.
  private var controlDepth = 0

  private func isElseIf(_ node: IfExprSyntax) -> Bool {
    node.parent?.as(IfExprSyntax.self)?.elseBody?.id == node.id
  }
}
