import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public struct PreviewMacro: DeclarationMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let closure = node.trailingClosure else {
            throw PreviewMacroError("Preview needs a trailing view builder")
        }
        let location = context.location(of: node, at: .afterLeadingTrivia, filePathMode: .filePath)
        let line = integerLiteral(location?.line)
        let file = stringLiteral(location?.file)
        let stem = sanitize(fileStem(file))
        let name = "Preview_\(stem)_\(line)"
        let body = closure.statements.description
        let decl: DeclSyntax = """
        private let __swiftuiPreviewRegistration: Void = {
            struct Body: View {
                var body: some View {
                    \(raw: body)
                }
            }
            PreviewCatalog.register(name: "\(raw: name)", id: "\(raw: name)") { Body() }
            PreviewCatalog.prefer("\(raw: name)")
        }()
        """
        return [decl]
    }
}

private func integerLiteral(_ expr: ExprSyntax?) -> Int {
    guard let text = expr?.as(IntegerLiteralExprSyntax.self)?.literal.text else { return 1 }
    return Int(text) ?? 1
}

private func stringLiteral(_ expr: ExprSyntax?) -> String {
    guard let text = expr?.description else { return "Preview.swift" }
    if text.hasPrefix("\""), text.hasSuffix("\""), text.count >= 2 {
        return String(text.dropFirst().dropLast())
    }
    return text
}

private func fileStem(_ file: String) -> String {
    let base = file.split(separator: "/").last.map(String.init) ?? file
    if base.hasSuffix(".swift") {
        return String(base.dropLast(6))
    }
    return base
}

private func sanitize(_ stem: String) -> String {
    String(stem.map { ch in
        ch.isLetter || ch.isNumber ? ch : "_"
    })
}

private struct PreviewMacroError: Error, CustomStringConvertible {
    var description: String
    init(_ description: String) { self.description = description }
}
