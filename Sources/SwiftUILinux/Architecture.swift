import Foundation

public protocol ViewModifier {
    associatedtype Body: View
    @ViewBuilder func body(content: Content) -> Body
    typealias Content = _ViewModifierContent
}

public struct _ViewModifierContent: View {
    var node: SceneNode?
    var inner: (any View)?
    public var body: Never { fatalError("_ViewModifierContent") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        if let inner { return inner.renderTree(ctx) }
        if let node { return node }
        return SceneNode(id: ctx.path, kind: "empty")
    }
}

public struct ModifiedContent<Content: View, Modifier: ViewModifier>: View {
    var content: Content
    var modifier: Modifier
    public init(content: Content, modifier: Modifier) {
        self.content = content
        self.modifier = modifier
    }
    public var body: Never { fatalError("ModifiedContent") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let box = _ViewModifierContent(node: nil, inner: content)
        return modifier.body(content: box).renderTree(ctx)
    }
}

public protocol PreferenceKey {
    associatedtype Value
    static var defaultValue: Value { get }
    static func reduce(value: inout Value, nextValue: () -> Value)
}

extension PreferenceKey where Value: ExpressibleByNilLiteral {
    public static var defaultValue: Value { nil }
}

enum PreferenceStore {
    static var values: [ObjectIdentifier: Any] = [:]
}

public struct PathShape: Shape {
    var builder: (inout Path) -> Void
    public init(_ builder: @escaping (inout Path) -> Void) {
        self.builder = builder
    }
    public var shapeName: String { "path" }
    public var body: Never { fatalError("Path") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode { shapeNode(ctx, name: "path", radius: 0) }
}

public struct Path: Shape {
    public init() {}
    public init(_ builder: (inout Path) -> Void) {
        var copy = Path()
        builder(&copy)
    }
    public var shapeName: String { "path" }
    public var body: Never { fatalError("Path") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode { shapeNode(ctx, name: "path", radius: 0) }
    public mutating func move(to point: CGPoint) { _ = point }
    public mutating func addLine(to point: CGPoint) { _ = point }
    public mutating func addRect(_ rect: CGRect) { _ = rect }
    public mutating func addEllipse(in rect: CGRect) { _ = rect }
    public mutating func closeSubpath() {}
}

public struct Ellipse: Shape {
    public init() {}
    public var shapeName: String { "ellipse" }
    public var body: Never { fatalError("Ellipse") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode { shapeNode(ctx, name: "ellipse", radius: 999) }
}

public struct UnevenRoundedRectangle: Shape {
    public var cornerRadius: Double
    public init(cornerRadii: RectangleCornerRadii = RectangleCornerRadii(), style: RoundedCornerStyle = .continuous) {
        self.cornerRadius = max(cornerRadii.topLeading, cornerRadii.topTrailing, cornerRadii.bottomLeading, cornerRadii.bottomTrailing)
        _ = style
    }
    public var shapeName: String { "roundedRect" }
    public var shapeRadius: Double { cornerRadius }
    public var body: Never { fatalError("UnevenRoundedRectangle") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode { shapeNode(ctx, name: shapeName, radius: cornerRadius) }
}

public struct RectangleCornerRadii {
    public var topLeading: Double
    public var bottomLeading: Double
    public var bottomTrailing: Double
    public var topTrailing: Double
    public init(topLeading: Double = 0, bottomLeading: Double = 0, bottomTrailing: Double = 0, topTrailing: Double = 0) {
        self.topLeading = topLeading
        self.bottomLeading = bottomLeading
        self.bottomTrailing = bottomTrailing
        self.topTrailing = topTrailing
    }
}

public struct ContainerRelativeShape: Shape {
    public init() {}
    public var shapeName: String { "roundedRect" }
    public var shapeRadius: Double { 12 }
    public var body: Never { fatalError("ContainerRelativeShape") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode { shapeNode(ctx, name: shapeName, radius: 12) }
}

public struct StrokeStyle {
    public var lineWidth: CGFloat
    public init(lineWidth: CGFloat = 1, lineCap: Int = 0, lineJoin: Int = 0, miterLimit: CGFloat = 10, dash: [CGFloat] = [], dashPhase: CGFloat = 0) {
        self.lineWidth = lineWidth
        _ = lineCap
        _ = lineJoin
        _ = miterLimit
        _ = dash
        _ = dashPhase
    }
}

extension Shape {
    public func fill<S: ShapeStyle>(_ style: S) -> some View {
        FilledStyle(shape: self, color: colorFromStyle(style))
    }
    public func stroke(_ color: Color, lineWidth: CGFloat = 1) -> some View {
        Stroked(shape: self, color: color, lineWidth: lineWidth)
    }
    public func stroke<S: ShapeStyle>(_ style: S, lineWidth: CGFloat = 1) -> some View {
        Stroked(shape: self, color: colorFromStyle(style), lineWidth: lineWidth)
    }
    public func strokeBorder(_ color: Color, lineWidth: CGFloat = 1) -> some View {
        Stroked(shape: self, color: color, lineWidth: lineWidth)
    }
    public func trim(from: CGFloat = 0, to: CGFloat = 1) -> some Shape {
        _ = from
        _ = to
        return self
    }
}

func colorFromStyle<S: ShapeStyle>(_ style: S) -> Color {
    if let color = style as? Color { return color }
    if let material = style as? Material {
        switch material.name {
        case "ultraThinMaterial", "thinMaterial": return Color.white.opacity(0.4)
        case "thickMaterial", "ultraThickMaterial": return Color.gray.opacity(0.7)
        default: return Color.gray.opacity(0.55)
        }
    }
    if let gradient = style as? LinearGradient {
        return gradientFill(gradient)
    }
    return .accentColor
}

func gradientFill(_ gradient: LinearGradient) -> Color {
    .accentColor
}

struct FilledStyle<S: Shape>: View {
    var shape: S
    var color: Color
    var body: Never { fatalError("FilledStyle") }
    func renderTree(_ ctx: RenderContext) -> SceneNode {
        var child = ctx
        child.env.foreground = color
        return shape.renderTree(child)
    }
}

struct Stroked<S: Shape>: View {
    var shape: S
    var color: Color
    var lineWidth: CGFloat
    var body: Never { fatalError("Stroked") }
    func renderTree(_ ctx: RenderContext) -> SceneNode {
        var node = shape.renderTree(ctx)
        node.props.fill = Color.clear.resolve(ctx.env.colorScheme)
        var mod = SceneMod(type: "border")
        mod.color = color.resolve(ctx.env.colorScheme)
        mod.width = lineWidth
        node.mods.append(mod)
        return node
    }
}

public enum SymbolRenderingMode {
    case monochrome, hierarchical, palette, multicolor
}

public enum ImageRenderingMode: Equatable {
    case original, template
}

public struct TextDateStyle: Equatable {
    var name: String
    public static let time = TextDateStyle(name: "time")
    public static let date = TextDateStyle(name: "date")
    public static let relative = TextDateStyle(name: "relative")
    public static let offset = TextDateStyle(name: "offset")
    public static let timer = TextDateStyle(name: "timer")
}
