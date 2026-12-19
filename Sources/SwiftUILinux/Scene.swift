@_exported import Observation
@_exported import Foundation
@_exported import CoreGraphics

public struct RGBA: Codable, Equatable {
    public var r: Double
    public var g: Double
    public var b: Double
    public var a: Double
    public init(r: Double, g: Double, b: Double, a: Double) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }
}

public struct SceneOption: Codable, Equatable {
    public var tag: String
    public var label: String
    public init(tag: String, label: String) {
        self.tag = tag
        self.label = label
    }
}

public struct SceneProps: Codable {
    public var text: String?
    public var view: String?
    public var font: String?
    public var fontSize: Double?
    public var fontWeight: Double?
    public var color: RGBA?
    public var fill: RGBA?
    public var bar: RGBA?
    public var tint: RGBA?
    public var alignment: String?
    public var spacing: Double?
    public var placeholder: String?
    public var isOn: Bool?
    public var value: Double?
    public var total: Double?
    public var title: String?
    public var navTitle: String?
    public var backVisible: Bool?
    public var selection: String?
    public var options: [SceneOption] = []
    public var systemName: String?
    public var name: String?
    public var shape: String?
    public var cornerRadius: Double?
    public var buttonStyle: String?
    public var pickerStyle: String?
    public var disabled: Bool?
    public var hidden: Bool?
    public var tag: String?
    public var typeName: String?
    public var columns: Int?
    public var action: String?
    public var header: String?
    public var footer: String?
    public var lineLimit: Int?
    public var monospacedDigit: Bool?
    public var markers: [String] = []
    public var minValue: Double?
    public var maxValue: Double?
    public var step: Double?
    public var secure: Bool?
    public var role: String?
    public var style: String?
    public var expanded: Bool?
    public var url: String?
    public var gradient: String?
    public var material: String?
    public var selected: String?
    public var tabs: [SceneOption] = []
    public init() {}
}

public struct SceneMod: Codable {
    public var type: String = ""
    public var edges: [String] = []
    public var amount: Double?
    public var width: Double?
    public var height: Double?
    public var minWidth: Double?
    public var maxWidth: Double?
    public var minHeight: Double?
    public var maxHeight: Double?
    public var alignment: String?
    public var color: RGBA?
    public var radius: Double?
    public var opacity: Double?
    public var x: Double?
    public var y: Double?
    public var blur: Double?
    public var shape: String?
    public var hidden: Bool?
    public var title: String?
    public var label: String?
    public var scale: Double?
    public var angle: Double?
    public init() {}
    public init(type: String) {
        self.type = type
    }
}

public struct SceneNode: Codable {
    public var id: String
    public var kind: String
    public var props: SceneProps
    public var children: [SceneNode]
    public var mods: [SceneMod]
    public init(id: String, kind: String, props: SceneProps = SceneProps(), children: [SceneNode] = [], mods: [SceneMod] = []) {
        self.id = id
        self.kind = kind
        self.props = props
        self.children = children
        self.mods = mods
    }
}

public enum ColorScheme: String, Equatable {
    case light
    case dark
}

public enum DynamicTypeSize: String, Equatable {
    case xSmall, small, medium, large, xLarge, xxLarge, xxxLarge
    case accessibility1, accessibility2, accessibility3, accessibility4, accessibility5
    public var scale: Double {
        switch self {
        case .xSmall: return 0.82
        case .small: return 0.88
        case .medium: return 0.94
        case .large: return 1
        case .xLarge: return 1.12
        case .xxLarge: return 1.23
        case .xxxLarge: return 1.35
        case .accessibility1: return 1.64
        case .accessibility2: return 1.94
        case .accessibility3: return 2.35
        case .accessibility4: return 2.76
        case .accessibility5: return 3.12
        }
    }
    public static func named(_ raw: String?) -> DynamicTypeSize {
        guard let raw, let size = DynamicTypeSize(rawValue: raw) else { return .large }
        return size
    }
}

public struct Font: Equatable {
    public var size: Double
    public var weight: Double
    public var name: String
    public var digitsAreMonospaced: Bool
    public init(size: Double, weight: Double, name: String, digitsAreMonospaced: Bool = false) {
        self.size = size
        self.weight = weight
        self.name = name
        self.digitsAreMonospaced = digitsAreMonospaced
    }
    public static let largeTitle = Font(size: 34, weight: 400, name: "largeTitle")
    public static let title = Font(size: 28, weight: 400, name: "title")
    public static let title2 = Font(size: 22, weight: 400, name: "title2")
    public static let title3 = Font(size: 20, weight: 400, name: "title3")
    public static let headline = Font(size: 17, weight: 600, name: "headline")
    public static let body = Font(size: 17, weight: 400, name: "body")
    public static let callout = Font(size: 16, weight: 400, name: "callout")
    public static let subheadline = Font(size: 15, weight: 400, name: "subheadline")
    public static let footnote = Font(size: 13, weight: 400, name: "footnote")
    public static let caption = Font(size: 12, weight: 400, name: "caption")
    public static let caption2 = Font(size: 11, weight: 400, name: "caption2")
    public static func system(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        Font(size: size, weight: weight.value, name: "system")
    }
    public func weight(_ weight: Font.Weight) -> Font {
        var copy = self
        copy.weight = weight.value
        return copy
    }
    public func monospacedDigit() -> Font {
        var copy = self
        copy.digitsAreMonospaced = true
        return copy
    }
    public struct Weight: Equatable {
        public var value: Double
        public init(value: Double) { self.value = value }
        public static let ultraLight = Weight(value: 100)
        public static let thin = Weight(value: 200)
        public static let light = Weight(value: 300)
        public static let regular = Weight(value: 400)
        public static let medium = Weight(value: 500)
        public static let semibold = Weight(value: 600)
        public static let bold = Weight(value: 700)
        public static let heavy = Weight(value: 800)
        public static let black = Weight(value: 900)
    }
    public enum Design { case `default`, monospaced, rounded, serif }
}

public protocol ShapeStyle {}

public struct Color: Equatable, ShapeStyle {
    var kind: Kind
    var fade: Double
    enum Kind: Equatable {
        case rgba(RGBA)
        case semantic(String)
    }
    public init(red: Double, green: Double, blue: Double, opacity: Double = 1) {
        kind = .rgba(RGBA(r: red, g: green, b: blue, a: opacity))
        fade = 1
    }
    public init(white: Double, opacity: Double = 1) {
        kind = .rgba(RGBA(r: white, g: white, b: white, a: opacity))
        fade = 1
    }
    public init(hue: Double, saturation: Double, brightness: Double, opacity: Double = 1) {
        let h = hue.truncatingRemainder(dividingBy: 1) * 6
        let s = min(max(saturation, 0), 1)
        let v = min(max(brightness, 0), 1)
        let i = Int(h)
        let f = h - Double(i)
        let p = v * (1 - s)
        let q = v * (1 - s * f)
        let t = v * (1 - s * (1 - f))
        let rgb: (Double, Double, Double)
        switch i % 6 {
        case 0: rgb = (v, t, p)
        case 1: rgb = (q, v, p)
        case 2: rgb = (p, v, t)
        case 3: rgb = (p, q, v)
        case 4: rgb = (t, p, v)
        default: rgb = (v, p, q)
        }
        kind = .rgba(RGBA(r: rgb.0, g: rgb.1, b: rgb.2, a: opacity))
        fade = 1
    }
    public init(_ name: String, bundle: Bundle? = nil) {
        _ = bundle
        kind = .semantic(name)
        fade = 1
    }
    init(semantic: String) {
        kind = .semantic(semantic)
        fade = 1
    }
    public func opacity(_ value: Double) -> Color {
        var copy = self
        copy.fade *= value
        return copy
    }
    public func resolve(_ scheme: ColorScheme) -> RGBA {
        var value: RGBA
        switch kind {
        case .rgba(let stored):
            value = stored
        case .semantic(let name):
            value = Color.semantic(name, scheme)
        }
        value.a *= fade
        return value
    }
    public static let clear = Color(red: 0, green: 0, blue: 0, opacity: 0)
    public static let white = Color(red: 1, green: 1, blue: 1)
    public static let black = Color(red: 0, green: 0, blue: 0)
    public static let red = Color(red: 1, green: 0.231, blue: 0.188)
    public static let orange = Color(red: 1, green: 0.584, blue: 0)
    public static let yellow = Color(red: 1, green: 0.800, blue: 0)
    public static let green = Color(red: 0.204, green: 0.780, blue: 0.349)
    public static let mint = Color(red: 0, green: 0.780, blue: 0.745)
    public static let teal = Color(red: 0.188, green: 0.690, blue: 0.780)
    public static let cyan = Color(red: 0.196, green: 0.678, blue: 0.902)
    public static let blue = Color(semantic: "systemBlue")
    public static let indigo = Color(red: 0.345, green: 0.337, blue: 0.839)
    public static let purple = Color(red: 0.686, green: 0.322, blue: 0.871)
    public static let pink = Color(red: 1, green: 0.176, blue: 0.333)
    public static let brown = Color(red: 0.635, green: 0.518, blue: 0.369)
    public static let gray = Color(red: 0.557, green: 0.557, blue: 0.576)
    public static let primary = Color(semantic: "primary")
    public static let secondary = Color(semantic: "secondary")
    public static let accentColor = Color(semantic: "systemBlue")
    public static let systemBlue = Color(semantic: "systemBlue")
    public static let systemBackground = Color(semantic: "systemBackground")
    public static let secondarySystemBackground = Color(semantic: "secondarySystemBackground")
    public static let separator = Color(semantic: "separator")
    static func semantic(_ name: String, _ scheme: ColorScheme) -> RGBA {
        let dark = scheme == .dark
        switch name {
        case "primary":
            return dark ? RGBA(r: 1, g: 1, b: 1, a: 1) : RGBA(r: 0, g: 0, b: 0, a: 1)
        case "secondary":
            return dark ? RGBA(r: 0.922, g: 0.922, b: 0.961, a: 0.6) : RGBA(r: 0.235, g: 0.235, b: 0.263, a: 0.6)
        case "systemBackground":
            return dark ? RGBA(r: 0, g: 0, b: 0, a: 1) : RGBA(r: 1, g: 1, b: 1, a: 1)
        case "secondarySystemBackground":
            return dark ? RGBA(r: 0.110, g: 0.110, b: 0.118, a: 1) : RGBA(r: 0.949, g: 0.949, b: 0.969, a: 1)
        case "separator":
            return dark ? RGBA(r: 0.329, g: 0.329, b: 0.345, a: 0.6) : RGBA(r: 0.235, g: 0.235, b: 0.263, a: 0.29)
        case "teal":
            return RGBA(r: 0.188, g: 0.690, b: 0.780, a: 1)
        case "mint":
            return RGBA(r: 0, g: 0.780, b: 0.745, a: 1)
        case "indigo":
            return RGBA(r: 0.345, g: 0.337, b: 0.839, a: 1)
        default:
            return dark ? RGBA(r: 0.039, g: 0.518, b: 1, a: 1) : RGBA(r: 0, g: 0.478, b: 1, a: 1)
        }
    }
}

extension ShapeStyle where Self == Color {
    public static var primary: Color { .primary }
    public static var secondary: Color { .secondary }
    public static var white: Color { .white }
    public static var black: Color { .black }
    public static var red: Color { .red }
    public static var blue: Color { .blue }
    public static var clear: Color { .clear }
    public static var gray: Color { .gray }
    public static var green: Color { .green }
    public static var orange: Color { .orange }
    public static var yellow: Color { .yellow }
    public static var mint: Color { .mint }
    public static var teal: Color { .teal }
    public static var cyan: Color { .cyan }
    public static var indigo: Color { .indigo }
    public static var purple: Color { .purple }
    public static var pink: Color { .pink }
    public static var brown: Color { .brown }
    public static var accentColor: Color { .accentColor }
    public static var systemBackground: Color { .systemBackground }
    public static var secondarySystemBackground: Color { .secondarySystemBackground }
}

public struct EdgeInsets: Equatable {
    public var top: CGFloat
    public var leading: CGFloat
    public var bottom: CGFloat
    public var trailing: CGFloat
    public init(top: CGFloat = 0, leading: CGFloat = 0, bottom: CGFloat = 0, trailing: CGFloat = 0) {
        self.top = top
        self.leading = leading
        self.bottom = bottom
        self.trailing = trailing
    }
    public static let zero = EdgeInsets()
}

public struct UnitPoint: Equatable {
    public var x: CGFloat
    public var y: CGFloat
    public init(x: CGFloat, y: CGFloat) {
        self.x = x
        self.y = y
    }
    public static let zero = UnitPoint(x: 0, y: 0)
    public static let center = UnitPoint(x: 0.5, y: 0.5)
    public static let leading = UnitPoint(x: 0, y: 0.5)
    public static let trailing = UnitPoint(x: 1, y: 0.5)
    public static let top = UnitPoint(x: 0.5, y: 0)
    public static let bottom = UnitPoint(x: 0.5, y: 1)
    public static let topLeading = UnitPoint(x: 0, y: 0)
    public static let topTrailing = UnitPoint(x: 1, y: 0)
    public static let bottomLeading = UnitPoint(x: 0, y: 1)
    public static let bottomTrailing = UnitPoint(x: 1, y: 1)
}

public struct Angle: Equatable {
    public var radians: Double
    public init(radians: Double) { self.radians = radians }
    public init(degrees: Double) { self.radians = degrees * Double.pi / 180 }
    public static func degrees(_ value: Double) -> Angle { Angle(degrees: value) }
    public static func radians(_ value: Double) -> Angle { Angle(radians: value) }
    public static let zero = Angle(radians: 0)
}

public struct Gradient: Equatable, ShapeStyle {
    public var colors: [Color]
    public init(colors: [Color]) { self.colors = colors }
    public init(stops: [Stop]) { self.colors = stops.map(\.color) }
    public struct Stop: Equatable {
        public var color: Color
        public var location: CGFloat
        public init(color: Color, location: CGFloat) {
            self.color = color
            self.location = location
        }
    }
}

public struct LinearGradient: View, ShapeStyle {
    var gradient: Gradient
    var startPoint: UnitPoint
    var endPoint: UnitPoint
    public init(gradient: Gradient, startPoint: UnitPoint, endPoint: UnitPoint) {
        self.gradient = gradient
        self.startPoint = startPoint
        self.endPoint = endPoint
    }
    public init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) {
        self.init(gradient: Gradient(colors: colors), startPoint: startPoint, endPoint: endPoint)
    }
    public var body: Never { fatalError("LinearGradient") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        gradientNode(ctx, kind: "linear", colors: gradient.colors)
    }
}

public struct RadialGradient: View, ShapeStyle {
    var gradient: Gradient
    var center: UnitPoint
    var startRadius: CGFloat
    var endRadius: CGFloat
    public init(gradient: Gradient, center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {
        self.gradient = gradient
        self.center = center
        self.startRadius = startRadius
        self.endRadius = endRadius
    }
    public init(colors: [Color], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) {
        self.init(gradient: Gradient(colors: colors), center: center, startRadius: startRadius, endRadius: endRadius)
    }
    public var body: Never { fatalError("RadialGradient") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        gradientNode(ctx, kind: "radial", colors: gradient.colors)
    }
}

public struct AngularGradient: View, ShapeStyle {
    var gradient: Gradient
    var center: UnitPoint
    public init(gradient: Gradient, center: UnitPoint, angle: Angle = .zero) {
        self.gradient = gradient
        self.center = center
        _ = angle
    }
    public init(colors: [Color], center: UnitPoint, angle: Angle = .zero) {
        self.init(gradient: Gradient(colors: colors), center: center, angle: angle)
    }
    public var body: Never { fatalError("AngularGradient") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        gradientNode(ctx, kind: "angular", colors: gradient.colors)
    }
}

func gradientNode(_ ctx: RenderContext, kind: String, colors: [Color]) -> SceneNode {
    var props = SceneProps()
    props.view = "Gradient"
    props.gradient = kind
    props.shape = "rect"
    let first = colors.first ?? .accentColor
    props.fill = first.resolve(ctx.env.colorScheme)
    props.color = props.fill
    if colors.count > 1 {
        props.tint = colors[1].resolve(ctx.env.colorScheme)
    }
    return SceneNode(id: ctx.path, kind: "gradient", props: props)
}

public struct Material: ShapeStyle {
    public var name: String
    public static let ultraThinMaterial = Material(name: "ultraThinMaterial")
    public static let thinMaterial = Material(name: "thinMaterial")
    public static let regularMaterial = Material(name: "regularMaterial")
    public static let thickMaterial = Material(name: "thickMaterial")
    public static let ultraThickMaterial = Material(name: "ultraThickMaterial")
}

extension ShapeStyle where Self == Material {
    public static var ultraThinMaterial: Material { .ultraThinMaterial }
    public static var thinMaterial: Material { .thinMaterial }
    public static var regularMaterial: Material { .regularMaterial }
    public static var thickMaterial: Material { .thickMaterial }
    public static var ultraThickMaterial: Material { .ultraThickMaterial }
}

public enum ControlSize: String {
    case mini, small, regular, large, extraLarge
}

public struct ButtonRole: Equatable {
    public var name: String
    public static let destructive = ButtonRole(name: "destructive")
    public static let cancel = ButtonRole(name: "cancel")
}

public protocol ButtonStyle {
    associatedtype Body: View
    typealias Configuration = ButtonStyleConfiguration
    @ViewBuilder func makeBody(configuration: Configuration) -> Body
}

public struct ButtonStyleConfiguration {
    public struct Label: View {
        var text: String
        public var body: Never { fatalError("ButtonStyleConfiguration.Label") }
        public func renderTree(_ ctx: RenderContext) -> SceneNode {
            Text(text).renderTree(ctx)
        }
    }
    public var role: ButtonRole?
    public var label: Label
    public var isPressed: Bool
}

public enum UserInterfaceSizeClass { case compact, regular }

public struct ScenePhase: Equatable {
    public static let active = ScenePhase()
    public static let inactive = ScenePhase()
    public static let background = ScenePhase()
}

public struct EditMode: Equatable {
    public static let inactive = EditMode()
    public static let transient = EditMode()
    public static let active = EditMode()
    public var isEditing: Bool { self != .inactive }
}

public struct OpenURLAction {
    public init() {}
    public func callAsFunction(_ url: URL) { _ = url }
}

public struct RefreshAction {
    public init() {}
    public func callAsFunction() async {}
}

public struct HorizontalAlignment: Equatable {
    public var name: String
    public init(name: String) { self.name = name }
    public static let leading = HorizontalAlignment(name: "leading")
    public static let center = HorizontalAlignment(name: "center")
    public static let trailing = HorizontalAlignment(name: "trailing")
}

public struct VerticalAlignment: Equatable {
    public var name: String
    public init(name: String) { self.name = name }
    public static let top = VerticalAlignment(name: "top")
    public static let center = VerticalAlignment(name: "center")
    public static let bottom = VerticalAlignment(name: "bottom")
}

public struct Alignment: Equatable {
    public var horizontal: HorizontalAlignment
    public var vertical: VerticalAlignment
    public init(horizontal: HorizontalAlignment, vertical: VerticalAlignment) {
        self.horizontal = horizontal
        self.vertical = vertical
    }
    public static let center = Alignment(horizontal: .center, vertical: .center)
    public static let leading = Alignment(horizontal: .leading, vertical: .center)
    public static let trailing = Alignment(horizontal: .trailing, vertical: .center)
    public static let top = Alignment(horizontal: .center, vertical: .top)
    public static let bottom = Alignment(horizontal: .center, vertical: .bottom)
}

public enum TextAlignment: String {
    case leading, center, trailing
}

public enum VerticalEdge: Equatable {
    case top
    case bottom
}

public enum HorizontalEdge: Equatable {
    case leading
    case trailing
}

public struct Edge {
    public struct Set: OptionSet {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let top = Set(rawValue: 1)
        public static let leading = Set(rawValue: 2)
        public static let bottom = Set(rawValue: 4)
        public static let trailing = Set(rawValue: 8)
        public static let all: Set = [.top, .leading, .bottom, .trailing]
        public static let horizontal: Set = [.leading, .trailing]
        public static let vertical: Set = [.top, .bottom]
        public var names: [String] {
            var list: [String] = []
            if contains(.top) { list.append("top") }
            if contains(.leading) { list.append("leading") }
            if contains(.bottom) { list.append("bottom") }
            if contains(.trailing) { list.append("trailing") }
            return list
        }
    }
}

public struct Axis {
    public struct Set: OptionSet {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let horizontal = Set(rawValue: 1)
        public static let vertical = Set(rawValue: 2)
    }
}

public enum RoundedCornerStyle { case continuous, circular }
public struct FillStyle { public init() {} }

public protocol PrimitiveButtonStyle {}
public struct DefaultButtonStyle: PrimitiveButtonStyle {}
public struct PlainButtonStyle: PrimitiveButtonStyle {}
public struct BorderlessButtonStyle: PrimitiveButtonStyle {}
public struct BorderedButtonStyle: PrimitiveButtonStyle {}
public struct BorderedProminentButtonStyle: PrimitiveButtonStyle {}

extension PrimitiveButtonStyle where Self == DefaultButtonStyle {
    public static var automatic: DefaultButtonStyle { DefaultButtonStyle() }
}
extension PrimitiveButtonStyle where Self == PlainButtonStyle {
    public static var plain: PlainButtonStyle { PlainButtonStyle() }
}
extension PrimitiveButtonStyle where Self == BorderlessButtonStyle {
    public static var borderless: BorderlessButtonStyle { BorderlessButtonStyle() }
}
extension PrimitiveButtonStyle where Self == BorderedButtonStyle {
    public static var bordered: BorderedButtonStyle { BorderedButtonStyle() }
}
extension PrimitiveButtonStyle where Self == BorderedProminentButtonStyle {
    public static var borderedProminent: BorderedProminentButtonStyle { BorderedProminentButtonStyle() }
}

func buttonStyleName<S: PrimitiveButtonStyle>(_ style: S) -> String {
    switch style {
    case is BorderedProminentButtonStyle: return "borderedProminent"
    case is BorderedButtonStyle: return "bordered"
    case is PlainButtonStyle: return "plain"
    case is BorderlessButtonStyle: return "borderless"
    default: return "automatic"
    }
}

public protocol PickerStyle {}
public struct DefaultPickerStyle: PickerStyle {}
public struct MenuPickerStyle: PickerStyle {}
public struct SegmentedPickerStyle: PickerStyle {}

extension PickerStyle where Self == DefaultPickerStyle {
    public static var automatic: DefaultPickerStyle { DefaultPickerStyle() }
}
extension PickerStyle where Self == MenuPickerStyle {
    public static var menu: MenuPickerStyle { MenuPickerStyle() }
}
extension PickerStyle where Self == SegmentedPickerStyle {
    public static var segmented: SegmentedPickerStyle { SegmentedPickerStyle() }
}

public struct InlinePickerStyle: PickerStyle {}
public struct WheelPickerStyle: PickerStyle {}
public struct NavigationLinkPickerStyle: PickerStyle {}
public struct PalettePickerStyle: PickerStyle {}

extension PickerStyle where Self == InlinePickerStyle {
    public static var inline: InlinePickerStyle { InlinePickerStyle() }
}
extension PickerStyle where Self == WheelPickerStyle {
    public static var wheel: WheelPickerStyle { WheelPickerStyle() }
}
extension PickerStyle where Self == NavigationLinkPickerStyle {
    public static var navigationLink: NavigationLinkPickerStyle { NavigationLinkPickerStyle() }
}
extension PickerStyle where Self == PalettePickerStyle {
    public static var palette: PalettePickerStyle { PalettePickerStyle() }
}

func pickerStyleName<S: PickerStyle>(_ style: S) -> String {
    switch style {
    case is SegmentedPickerStyle: return "segmented"
    case is MenuPickerStyle: return "menu"
    case is InlinePickerStyle: return "inline"
    case is WheelPickerStyle: return "wheel"
    case is NavigationLinkPickerStyle: return "navigationLink"
    case is PalettePickerStyle: return "palette"
    default: return "menu"
    }
}

public protocol ToggleStyle {}
public struct DefaultToggleStyle: ToggleStyle {}
public struct SwitchToggleStyle: ToggleStyle {}
public struct ButtonToggleStyle: ToggleStyle {}
public struct CheckboxToggleStyle: ToggleStyle {}

extension ToggleStyle where Self == DefaultToggleStyle {
    public static var automatic: DefaultToggleStyle { DefaultToggleStyle() }
}
extension ToggleStyle where Self == SwitchToggleStyle {
    public static var `switch`: SwitchToggleStyle { SwitchToggleStyle() }
}
extension ToggleStyle where Self == ButtonToggleStyle {
    public static var button: ButtonToggleStyle { ButtonToggleStyle() }
}
extension ToggleStyle where Self == CheckboxToggleStyle {
    public static var checkbox: CheckboxToggleStyle { CheckboxToggleStyle() }
}

func toggleStyleName<S: ToggleStyle>(_ style: S) -> String {
    switch style {
    case is ButtonToggleStyle: return "button"
    case is CheckboxToggleStyle: return "checkbox"
    default: return "switch"
    }
}

func buttonStyleNameFromButtonStyle<S: ButtonStyle>(_ style: S) -> String {
    _ = style
    return "automatic"
}

func layoutLength(_ value: CGFloat?) -> Double? {
    guard let value else { return nil }
    if value.isFinite { return value }
    return 100000
}

func tagString<H: Hashable>(_ value: H) -> String {
    if let text = value as? String { return text }
    if let number = value as? Int { return String(number) }
    if let number = value as? Double { return String(number) }
    return String(describing: value)
}

func flattenNodes(_ node: SceneNode) -> [SceneNode] {
    if node.kind == "group" || node.kind == "empty" || node.kind == "foreach" {
        return node.children.flatMap(flattenNodes)
    }
    return [node]
}

public func encodeScene(_ node: SceneNode) -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    guard let data = try? encoder.encode(node), let text = String(data: data, encoding: .utf8) else {
        return #"{"id":"error","kind":"error","props":{"text":"encode failed"},"children":[],"mods":[]}"#
    }
    return text
}
