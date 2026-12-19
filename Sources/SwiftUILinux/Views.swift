public struct Text: View {
    var content: String
    public init(_ content: String) { self.content = content }
    public init<S: StringProtocol>(_ content: S) { self.content = String(content) }
    public init(_ date: Date, style: TextDateStyle) {
        let formatter = DateFormatter()
        if style == .time {
            formatter.timeStyle = .short
            formatter.dateStyle = .none
        } else if style == .date {
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
        } else {
            formatter.dateStyle = .medium
            formatter.timeStyle = .short
        }
        self.content = formatter.string(from: date)
    }
    public static func + (lhs: Text, rhs: Text) -> Text {
        Text(lhs.content + rhs.content)
    }
    public var body: Never { fatalError("Text") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let font = ctx.env.font ?? .body
        let color = (ctx.env.foreground ?? .primary).resolve(ctx.env.colorScheme)
        var props = SceneProps()
        props.text = content
        props.view = "Text"
        props.font = font.name
        props.fontSize = font.size * ctx.env.dynamicTypeSize.scale
        props.fontWeight = font.weight
        props.color = color
        props.alignment = ctx.env.textAlignment.rawValue
        props.lineLimit = ctx.env.lineLimit
        props.monospacedDigit = font.digitsAreMonospaced
        return SceneNode(id: ctx.path, kind: "text", props: props)
    }
}

public struct Button<Label: View>: View {
    var label: Label
    var action: () -> Void
    var role: ButtonRole?
    public init(_ title: String, action: @escaping () -> Void) where Label == Text {
        self.label = Text(title)
        self.action = action
        self.role = nil
    }
    public init(_ title: String, role: ButtonRole?, action: @escaping () -> Void) where Label == Text {
        self.label = Text(title)
        self.action = action
        self.role = role
    }
    public init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
        self.role = nil
    }
    public init(role: ButtonRole?, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
        self.role = role
    }
    public var body: Never { fatalError("Button") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var labelCtx = ctx.child(0)
        if ctx.env.buttonStyle == "borderedProminent" && labelCtx.env.foreground == nil {
            labelCtx.env.foreground = .white
        }
        ctx.session.actions[ctx.path] = action
        var props = SceneProps()
        props.view = "Button"
        props.action = "tap"
        props.buttonStyle = ctx.env.buttonStyle
        props.tint = (ctx.env.tint ?? .systemBlue).resolve(ctx.env.colorScheme)
        props.disabled = !ctx.env.isEnabled
        props.role = role?.name
        if role?.name == "destructive" {
            props.tint = Color.red.resolve(ctx.env.colorScheme)
        }
        return SceneNode(id: ctx.path, kind: "button", props: props, children: [label.renderTree(labelCtx)])
    }
}

public struct Label<Title: View, Icon: View>: View {
    var title: Title
    var icon: Icon
    public init(_ title: String, systemImage: String) where Title == Text, Icon == Image {
        self.title = Text(title)
        self.icon = Image(systemName: systemImage)
    }
    public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) {
        self.title = title()
        self.icon = icon()
    }
    public var body: Never { fatalError("Label") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "Label"
        props.spacing = 8
        props.alignment = "center"
        return SceneNode(id: ctx.path, kind: "label", props: props, children: [
            icon.renderTree(ctx.child(0)),
            title.renderTree(ctx.child(1)),
        ])
    }
}

public struct Image: View {
    var name: String?
    var systemName: String?
    var isResizable = false
    var rendering = "original"
    public init(_ name: String) {
        self.name = name
        self.systemName = nil
    }
    public init(_ name: String, bundle: Bundle?) {
        self.name = name
        self.systemName = nil
        _ = bundle
    }
    public init(systemName: String) {
        self.name = nil
        self.systemName = systemName
    }
    public func resizable() -> Image {
        var copy = self
        copy.isResizable = true
        return copy
    }
    public func scaledToFit() -> some View { self }
    public func scaledToFill() -> some View { self }
    public func renderingMode(_ mode: ImageRenderingMode) -> Image {
        var copy = self
        copy.rendering = mode == .template ? "template" : "original"
        return copy
    }
    public func symbolRenderingMode(_ mode: SymbolRenderingMode) -> Image {
        _ = mode
        return self
    }
    public var body: Never { fatalError("Image") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "Image"
        if let systemName {
            props.systemName = systemName
            props.style = rendering
            return SceneNode(id: ctx.path, kind: "symbol", props: props)
        }
        props.name = name
        props.style = rendering
        return SceneNode(id: ctx.path, kind: "image", props: props)
    }
}

public struct TextField<Label: View>: View {
    var title: String
    var text: Binding<String>
    var label: Label?
    public init(_ title: String, text: Binding<String>) where Label == Text {
        self.title = title
        self.text = text
        self.label = nil
    }
    public init(text: Binding<String>, @ViewBuilder label: () -> Label) {
        self.title = ""
        self.text = text
        self.label = label()
    }
    public var body: Never { fatalError("TextField") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let binding = text
        ctx.session.textSetters[ctx.path] = { binding.wrappedValue = $0 }
        var props = SceneProps()
        props.view = "TextField"
        props.text = binding.wrappedValue
        props.placeholder = title
        props.color = (ctx.env.foreground ?? .primary).resolve(ctx.env.colorScheme)
        return SceneNode(id: ctx.path, kind: "textfield", props: props)
    }
}

public struct Toggle<Label: View>: View {
    var title: String
    var isOn: Binding<Bool>
    var label: Label?
    public init(_ title: String, isOn: Binding<Bool>) where Label == Text {
        self.title = title
        self.isOn = isOn
        self.label = nil
    }
    public init(isOn: Binding<Bool>, @ViewBuilder label: () -> Label) {
        self.title = ""
        self.isOn = isOn
        self.label = label()
    }
    public var body: Never { fatalError("Toggle") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let binding = isOn
        ctx.session.actions[ctx.path] = { binding.wrappedValue.toggle() }
        ctx.session.boolSetters[ctx.path] = { binding.wrappedValue = $0 }
        var props = SceneProps()
        props.view = "Toggle"
        props.title = title
        props.text = title
        props.isOn = binding.wrappedValue
        props.tint = (ctx.env.tint ?? .systemBlue).resolve(ctx.env.colorScheme)
        props.color = (ctx.env.foreground ?? .primary).resolve(ctx.env.colorScheme)
        props.style = ctx.env.toggleStyle
        var children: [SceneNode] = []
        if let label { children = [label.renderTree(ctx.child(0))] }
        return SceneNode(id: ctx.path, kind: "toggle", props: props, children: children)
    }
}

public struct Picker<Label: View, Selection: Hashable, Content: View>: View {
    var title: String
    var selection: Binding<Selection>
    var content: Content
    var label: Label?
    public init(_ title: String, selection: Binding<Selection>, @ViewBuilder content: () -> Content) where Label == Text {
        self.title = title
        self.selection = selection
        self.content = content()
        self.label = nil
    }
    public init(selection: Binding<Selection>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.title = ""
        self.selection = selection
        self.content = content()
        self.label = label()
    }
    public var body: Never { fatalError("Picker") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let binding = selection
        ctx.session.collectingOptions = true
        ctx.session.optionBuffer = []
        _ = content.renderTree(ctx.child("options"))
        ctx.session.collectingOptions = false
        let options = ctx.session.optionBuffer
        ctx.session.optionBuffer = []
        ctx.session.selectSetters[ctx.path] = { any in
            let wanted = (any.base as? String) ?? tagString(any)
            if let match = options.first(where: { $0.tag == wanted }), let value = match.value.base as? Selection {
                binding.wrappedValue = value
            } else if let value = any.base as? Selection {
                binding.wrappedValue = value
            }
        }
        var props = SceneProps()
        props.view = "Picker"
        props.title = title
        props.selection = tagString(binding.wrappedValue)
        props.pickerStyle = ctx.env.pickerStyle
        props.options = options.map { SceneOption(tag: $0.tag, label: $0.label) }
        var children: [SceneNode] = []
        if let label {
            children = [label.renderTree(ctx.child("label"))]
            if props.title?.isEmpty != false, let text = children.first?.props.text {
                props.title = text
            }
        }
        return SceneNode(id: ctx.path, kind: "picker", props: props, children: children)
    }
}

public struct ProgressView<Label: View>: View {
    var title: String
    var value: Double?
    var total: Double
    public init(_ title: String) where Label == Text {
        self.title = title
        self.value = nil
        self.total = 1
    }
    public init<V: BinaryFloatingPoint>(value: V?, total: V = 1) where Label == EmptyView {
        self.title = ""
        self.value = value.map { Double($0) }
        self.total = Double(total)
    }
    public init(_ title: String, value: Double?, total: Double = 1) where Label == Text {
        self.title = title
        self.value = value
        self.total = total
    }
    public var body: Never { fatalError("ProgressView") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "ProgressView"
        props.title = title
        props.value = value
        props.total = total
        props.tint = (ctx.env.tint ?? .systemBlue).resolve(ctx.env.colorScheme)
        return SceneNode(id: ctx.path, kind: "progress", props: props)
    }
}

public protocol Shape: View {
    var shapeName: String { get }
    var shapeRadius: Double { get }
}

extension Shape {
    public var shapeRadius: Double { 0 }
    public func fill(_ color: Color) -> some View {
        Filled(shape: self, color: color)
    }
}

struct Filled<S: Shape>: View {
    var shape: S
    var color: Color
    var body: Never { fatalError("Filled") }
    func renderTree(_ ctx: RenderContext) -> SceneNode {
        var child = ctx
        child.env.foreground = color
        return shape.renderTree(child)
    }
}

public struct Rectangle: Shape {
    public init() {}
    public var shapeName: String { "rect" }
    public var body: Never { fatalError("Rectangle") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode { shapeNode(ctx, name: shapeName, radius: 0) }
}

public struct RoundedRectangle: Shape {
    public var cornerRadius: Double
    public init(cornerRadius: Double, style: RoundedCornerStyle = .continuous) { self.cornerRadius = cornerRadius }
    public var shapeName: String { "roundedRect" }
    public var shapeRadius: Double { cornerRadius }
    public var body: Never { fatalError("RoundedRectangle") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode { shapeNode(ctx, name: shapeName, radius: cornerRadius) }
}

public struct Circle: Shape {
    public init() {}
    public var shapeName: String { "circle" }
    public var body: Never { fatalError("Circle") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode { shapeNode(ctx, name: "circle", radius: 999) }
}

public struct Capsule: Shape {
    public init() {}
    public var shapeName: String { "capsule" }
    public var body: Never { fatalError("Capsule") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode { shapeNode(ctx, name: "capsule", radius: 999) }
}

func shapeNode(_ ctx: RenderContext, name: String, radius: Double) -> SceneNode {
    var props = SceneProps()
    props.view = "Shape"
    props.shape = name
    props.cornerRadius = radius
    props.fill = ctx.env.foreground?.resolve(ctx.env.colorScheme)
    props.color = props.fill
    return SceneNode(id: ctx.path, kind: "shape", props: props)
}

extension Color: View {
    public var body: Never { fatalError("Color") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "Color"
        props.shape = "rect"
        props.fill = resolve(ctx.env.colorScheme)
        props.color = props.fill
        return SceneNode(id: ctx.path, kind: "color", props: props)
    }
}

public struct VStack<Content: View>: View {
    var alignment: HorizontalAlignment
    var spacing: Double?
    var content: Content
    public init(alignment: HorizontalAlignment = .center, spacing: Double? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }
    public var body: Never { fatalError("VStack") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        stack(ctx, kind: "vstack", alignment: alignment.name, spacing: spacing ?? 8, view: "VStack")
    }
    func stack(_ ctx: RenderContext, kind: String, alignment: String, spacing: Double, view: String) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = view
        props.alignment = alignment
        props.spacing = spacing
        return SceneNode(id: ctx.path, kind: kind, props: props, children: flattenNodes(built))
    }
}

public struct HStack<Content: View>: View {
    var alignment: VerticalAlignment
    var spacing: Double?
    var content: Content
    public init(alignment: VerticalAlignment = .center, spacing: Double? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }
    public var body: Never { fatalError("HStack") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "HStack"
        props.alignment = alignment.name
        props.spacing = spacing ?? 8
        return SceneNode(id: ctx.path, kind: "hstack", props: props, children: flattenNodes(built))
    }
}

public struct ZStack<Content: View>: View {
    var alignment: Alignment
    var content: Content
    public init(alignment: Alignment = .center, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.content = content()
    }
    public var body: Never { fatalError("ZStack") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "ZStack"
        props.alignment = alignment.horizontal.name
        return SceneNode(id: ctx.path, kind: "zstack", props: props, children: flattenNodes(built))
    }
}

public struct Spacer: View {
    public init() {}
    public var body: Never { fatalError("Spacer") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "Spacer"
        return SceneNode(id: ctx.path, kind: "spacer", props: props)
    }
}

public struct Divider: View {
    public init() {}
    public var body: Never { fatalError("Divider") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "Divider"
        props.color = Color.separator.resolve(ctx.env.colorScheme)
        return SceneNode(id: ctx.path, kind: "divider", props: props)
    }
}

public struct Group<Content: View>: View {
    var content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: Never { fatalError("Group") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var node = content.renderTree(ctx)
        if node.kind != "group" {
            node = SceneNode(id: ctx.path, kind: "group", children: [node])
        }
        return node
    }
}

public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content: View>: View {
    var data: Data
    var id: KeyPath<Data.Element, ID>
    var content: (Data.Element) -> Content
    public init(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder content: @escaping (Data.Element) -> Content) {
        self.data = data
        self.id = id
        self.content = content
    }
    public init(_ data: Data, @ViewBuilder content: @escaping (Data.Element) -> Content) where ID == Data.Element.ID, Data.Element: Identifiable {
        self.init(data, id: \.id, content: content)
    }
    public var body: Never { fatalError("ForEach") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var children: [SceneNode] = []
        for element in data {
            let ident = tagString(element[keyPath: id])
            children.append(content(element).renderTree(ctx.child(ident)))
        }
        var props = SceneProps()
        props.view = "ForEach"
        return SceneNode(id: ctx.path, kind: "foreach", props: props, children: children)
    }
}

extension ForEach where Data == [Int], ID == Int {
    public init(_ data: Range<Int>, @ViewBuilder content: @escaping (Int) -> Content) {
        self.init(Array(data), id: \.self, content: content)
    }
}

public struct ScrollView<Content: View>: View {
    var content: Content
    public init(_ axes: Axis.Set = .vertical, showsIndicators: Bool = true, @ViewBuilder content: () -> Content) {
        self.content = content()
    }
    public var body: Never { fatalError("ScrollView") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "ScrollView"
        return SceneNode(id: ctx.path, kind: "scroll", props: props, children: flattenNodes(built))
    }
}

public struct List<Content: View>: View {
    var content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: Never { fatalError("List") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "List"
        return SceneNode(id: ctx.path, kind: "list", props: props, children: flattenNodes(built))
    }
}

public struct Section<Content: View, Header: View, Footer: View>: View {
    var content: Content
    var header: Header?
    var footer: Footer?
    var title: String
    public init(@ViewBuilder content: () -> Content) where Header == EmptyView, Footer == EmptyView {
        self.content = content()
        self.header = nil
        self.footer = nil
        self.title = ""
    }
    public init(_ title: String, @ViewBuilder content: () -> Content) where Header == Text, Footer == EmptyView {
        self.content = content()
        self.header = nil
        self.footer = nil
        self.title = title
    }
    public init(_ title: String, @ViewBuilder content: () -> Content, @ViewBuilder footer: () -> Footer) where Header == Text {
        self.content = content()
        self.header = nil
        self.footer = footer()
        self.title = title
    }
    public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Header) where Footer == EmptyView {
        self.content = content()
        self.header = header()
        self.footer = nil
        self.title = ""
    }
    public init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Header, @ViewBuilder footer: () -> Footer) {
        self.content = content()
        self.header = header()
        self.footer = footer()
        self.title = ""
    }
    public init(header: Header, footer: Footer, @ViewBuilder content: () -> Content) {
        self.content = content()
        self.header = header
        self.footer = footer
        self.title = ""
    }
    public var body: Never { fatalError("Section") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "Section"
        props.header = title
        var children = flattenNodes(built)
        if let header { children.insert(header.renderTree(ctx.child("header")), at: 0) }
        if let footer { children.append(footer.renderTree(ctx.child("footer"))) }
        return SceneNode(id: ctx.path, kind: "section", props: props, children: children)
    }
}

public struct Form<Content: View>: View {
    var content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: Never { fatalError("Form") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "Form"
        return SceneNode(id: ctx.path, kind: "form", props: props, children: flattenNodes(built))
    }
}

public struct GridItem {
    public enum Size { case flexible, fixed(Double), adaptive(minimum: Double) }
    public init(_ size: Size = .flexible, spacing: Double? = nil, alignment: Alignment? = nil) {}
}

public struct LazyVGrid<Content: View>: View {
    var columns: Int
    var spacing: Double?
    var content: Content
    public init(columns: [GridItem], alignment: HorizontalAlignment = .center, spacing: Double? = nil, @ViewBuilder content: () -> Content) {
        self.columns = columns.count
        self.spacing = spacing
        self.content = content()
    }
    public var body: Never { fatalError("LazyVGrid") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "LazyVGrid"
        props.columns = columns
        props.spacing = spacing ?? 8
        return SceneNode(id: ctx.path, kind: "lazyvgrid", props: props, children: flattenNodes(built))
    }
}

public struct NavigationPath {
    public init() {}
}

public struct NavigationStack<Content: View>: View {
    var content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public init(path: Binding<NavigationPath>, @ViewBuilder content: () -> Content) { self.content = content() }
    public var body: Never { fatalError("NavigationStack") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let navID = ctx.path
        ctx.session.cover[navID] = nil
        var childCtx = ctx
        childCtx.navID = navID
        let root = content.renderTree(childCtx.child("root"))
        let rootTitle = ctx.session.navTitle[navID]
        let stack = ctx.session.nav[navID] ?? []
        var shown: SceneNode
        var back = false
        if let top = stack.last {
            ctx.session.navTitle[navID] = nil
            shown = top.render(childCtx.child("dest\(stack.count)"))
            back = true
        } else if let cover = ctx.session.cover[navID] {
            ctx.session.navTitle[navID] = nil
            shown = cover(childCtx.child("cover"))
            back = true
        } else {
            shown = root
        }
        let title = ctx.session.navTitle[navID] ?? rootTitle ?? ""
        ctx.session.navTitle[navID] = title
        var props = SceneProps()
        props.view = "NavigationStack"
        props.navTitle = title
        props.title = title
        props.backVisible = back
        props.fill = Color.systemBackground.resolve(ctx.env.colorScheme)
        props.color = Color.primary.resolve(ctx.env.colorScheme)
        props.bar = Color.secondarySystemBackground.resolve(ctx.env.colorScheme)
        return SceneNode(id: navID, kind: "navstack", props: props, children: flattenNodes(shown))
    }
}

public struct NavigationLink<Label: View, Destination: View>: View {
    var label: Label
    var destination: Destination
    public init(_ title: String, destination: Destination) where Label == Text {
        self.label = Text(title)
        self.destination = destination
    }
    public init(_ title: String, @ViewBuilder destination: () -> Destination) where Label == Text {
        self.label = Text(title)
        self.destination = destination()
    }
    public init(destination: Destination, @ViewBuilder label: () -> Label) {
        self.destination = destination
        self.label = label()
    }
    public init(@ViewBuilder destination: () -> Destination, @ViewBuilder label: () -> Label) {
        self.destination = destination()
        self.label = label()
    }
    public var body: Never { fatalError("NavigationLink") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let dest = destination
        let navID = ctx.navID ?? ""
        let session = ctx.session
        session.actions[ctx.path] = {
            session.nav[navID, default: []].append(NavItem { child in dest.renderTree(child) })
        }
        var props = SceneProps()
        props.view = "NavigationLink"
        props.action = "tap"
        props.buttonStyle = "plain"
        props.tint = (ctx.env.tint ?? .systemBlue).resolve(ctx.env.colorScheme)
        return SceneNode(id: ctx.path, kind: "navlink", props: props, children: [label.renderTree(ctx.child(0))])
    }
}
