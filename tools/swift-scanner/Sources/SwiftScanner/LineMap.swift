import SwiftSyntax

/// Line numbers for syntax nodes, and which lines hold code (a token) rather than blanks or
/// comments, so a 40-line function with 15 lines of doc comment counts as 25.
struct LineMap {
  private let converter: SourceLocationConverter
  private let code: Set<Int>
  let total: Int

  init(_ tree: SourceFileSyntax, file: String) {
    converter = SourceLocationConverter(fileName: file, tree: tree)
    var code = Set<Int>()
    for token in tree.tokens(viewMode: .sourceAccurate) where token.tokenKind != .endOfFile {
      let first = converter.location(for: token.positionAfterSkippingLeadingTrivia).line
      let last = converter.location(for: token.endPositionBeforeTrailingTrivia).line
      code.formUnion(first...max(first, last))
    }
    self.code = code
    total = converter.location(for: tree.endPosition).line
  }

  /// The line `node` starts on, after its leading comments.
  func line(_ node: some SyntaxProtocol) -> Int {
    converter.location(for: node.positionAfterSkippingLeadingTrivia).line
  }

  /// Lines of code `node` spans.
  func codeLines(in node: some SyntaxProtocol) -> Int {
    let first = line(node)
    let last = converter.location(for: node.endPositionBeforeTrailingTrivia).line
    guard last >= first else { return 0 }
    return (first...last).count { code.contains($0) }
  }
}
