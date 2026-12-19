import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public struct EntryMacro: AccessorMacro, PeerMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingAccessorsOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [AccessorDeclSyntax] {
        _ = node
        _ = context
        guard let variable = declaration.as(VariableDeclSyntax.self),
              let binding = variable.bindings.first,
              let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else {
            return []
        }
        return [
            """
            get { self[__Key_\(raw: name).self] }
            """,
            """
            set { self[__Key_\(raw: name).self] = newValue }
            """,
        ]
    }

    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        _ = node
        _ = context
        guard let variable = declaration.as(VariableDeclSyntax.self),
              let binding = variable.bindings.first,
              let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else {
            return []
        }
        let type = binding.typeAnnotation?.type.description ?? "String"
        let value = binding.initializer?.value.description ?? "0"
        return [
            """
            struct __Key_\(raw: name): EnvironmentKey {
                static var defaultValue: \(raw: type) { \(raw: value) }
            }
            """
        ]
    }
}
