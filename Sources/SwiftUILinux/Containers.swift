import Foundation

public struct LazyVStack<Content: View>: View {
    var alignment: HorizontalAlignment
    var spacing: Double?
    var content: Content
    public init(alignment: HorizontalAlignment = .center, spacing: Double? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }
    public var body: Never { fatalError("LazyVStack") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "LazyVStack"
        props.alignment = alignment.name
        props.spacing = spacing ?? 8
        return SceneNode(id: ctx.path, kind: "vstack", props: props, children: flattenNodes(built))
    }
}

public struct LazyHStack<Content: View>: View {
    var alignment: VerticalAlignment
    var spacing: Double?
    var content: Content
    public init(alignment: VerticalAlignment = .center, spacing: Double? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }
    public var body: Never { fatalError("LazyHStack") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "LazyHStack"
        props.alignment = alignment.name
        props.spacing = spacing ?? 8
        return SceneNode(id: ctx.path, kind: "hstack", props: props, children: flattenNodes(built))
    }
}

public struct LazyHGrid<Content: View>: View {
    var rows: Int
    var spacing: Double?
    var content: Content
    public init(rows: [GridItem], alignment: VerticalAlignment = .center, spacing: Double? = nil, @ViewBuilder content: () -> Content) {
        self.rows = rows.count
        self.spacing = spacing
        self.content = content()
    }
    public var body: Never { fatalError("LazyHGrid") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "LazyHGrid"
        props.columns = rows
        props.spacing = spacing ?? 8
        return SceneNode(id: ctx.path, kind: "lazyvgrid", props: props, children: flattenNodes(built))
    }
}

public struct Grid<Content: View>: View {
    var alignment: Alignment
    var horizontalSpacing: Double?
    var verticalSpacing: Double?
    var content: Content
    public init(alignment: Alignment = .center, horizontalSpacing: Double? = nil, verticalSpacing: Double? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
        self.content = content()
    }
    public var body: Never { fatalError("Grid") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "Grid"
        props.alignment = alignment.horizontal.name
        props.spacing = verticalSpacing ?? 8
        return SceneNode(id: ctx.path, kind: "vstack", props: props, children: flattenNodes(built))
    }
}

public struct GridRow<Content: View>: View {
    var alignment: VerticalAlignment?
    var content: Content
    public init(alignment: VerticalAlignment? = nil, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.content = content()
    }
    public var body: Never { fatalError("GridRow") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "GridRow"
        props.alignment = alignment?.name ?? "center"
        props.spacing = 8
        return SceneNode(id: ctx.path, kind: "hstack", props: props, children: flattenNodes(built))
    }
}

public struct ViewThatFits<Content: View>: View {
    var axes: Axis.Set
    var content: Content
    public init(in axes: Axis.Set = [.horizontal, .vertical], @ViewBuilder content: () -> Content) {
        self.axes = axes
        self.content = content()
    }
    public var body: Never { fatalError("ViewThatFits") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        _ = axes
        let built = content.renderTree(ctx.child("content"))
        let children = flattenNodes(built)
        if let first = children.first { return first }
        return SceneNode(id: ctx.path, kind: "empty")
    }
}

public struct GeometryProxy {
    public var size: CGSize
    public var safeAreaInsets: EdgeInsets
    public init(size: CGSize, safeAreaInsets: EdgeInsets = .zero) {
        self.size = size
        self.safeAreaInsets = safeAreaInsets
    }
    public func frame(in coordinateSpace: CoordinateSpace) -> CGRect {
        _ = coordinateSpace
        return CGRect(origin: .zero, size: size)
    }
}

public enum CoordinateSpace {
    case local
    case global
    case named(String)
}

public struct GeometryReader<Content: View>: View {
    var content: (GeometryProxy) -> Content
    public init(@ViewBuilder content: @escaping (GeometryProxy) -> Content) {
        self.content = content
    }
    public var body: Never { fatalError("GeometryReader") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let width = ctx.session.config.width ?? 393
        let height = ctx.session.config.height ?? 852
        let proxy = GeometryProxy(size: CGSize(width: width, height: height))
        let built = content(proxy).renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "GeometryReader"
        return SceneNode(id: ctx.path, kind: "group", props: props, children: flattenNodes(built))
    }
}

public struct AnyView: View {
    var base: any View
    public init<V: View>(_ view: V) { base = view }
    public init<V: View>(erasing view: V) { base = view }
    public var body: Never { fatalError("AnyView") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        base.renderTree(ctx)
    }
}

public struct AsyncImage<Content: View>: View {
    var url: URL?
    var content: ((Image) -> Content)?
    var placeholder: (() -> Content)?
    public init(url: URL?, scale: CGFloat = 1) where Content == Image {
        self.url = url
        self.content = nil
        self.placeholder = nil
        _ = scale
    }
    public init(url: URL?, scale: CGFloat = 1, @ViewBuilder content: @escaping (Image) -> Content, @ViewBuilder placeholder: @escaping () -> Content) {
        self.url = url
        self.content = content
        self.placeholder = placeholder
        _ = scale
    }
    public var body: Never { fatalError("AsyncImage") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let name = url?.lastPathComponent ?? "async"
        if let content {
            return content(Image(name)).renderTree(ctx)
        }
        return Image(name).renderTree(ctx)
    }
}

public struct GroupBox<Label: View, Content: View>: View {
    var label: Label?
    var title: String
    var content: Content
    public init(@ViewBuilder content: () -> Content) where Label == EmptyView {
        self.label = nil
        self.title = ""
        self.content = content()
    }
    public init(_ title: String, @ViewBuilder content: () -> Content) where Label == Text {
        self.label = Text(title)
        self.title = title
        self.content = content()
    }
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.label = label()
        self.title = ""
        self.content = content()
    }
    public var body: Never { fatalError("GroupBox") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var children: [SceneNode] = []
        if let label { children.append(label.renderTree(ctx.child("label"))) }
        children.append(contentsOf: flattenNodes(content.renderTree(ctx.child("content"))))
        var props = SceneProps()
        props.view = "GroupBox"
        props.title = title
        props.fill = Color.secondarySystemBackground.resolve(ctx.env.colorScheme)
        return SceneNode(id: ctx.path, kind: "groupBox", props: props, children: children)
    }
}

public struct LabeledContent<Label: View, Content: View>: View {
    var label: Label
    var content: Content
    var title: String
    public init(_ title: String, @ViewBuilder content: () -> Content) where Label == Text {
        self.label = Text(title)
        self.content = content()
        self.title = title
    }
    public init(_ title: String, value: String) where Label == Text, Content == Text {
        self.label = Text(title)
        self.content = Text(value)
        self.title = title
    }
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.label = label()
        self.content = content()
        self.title = ""
    }
    public var body: Never { fatalError("LabeledContent") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "LabeledContent"
        props.title = title
        return SceneNode(id: ctx.path, kind: "labeledContent", props: props, children: [
            label.renderTree(ctx.child(0)),
            content.renderTree(ctx.child(1)),
        ])
    }
}

public struct OptionalText: View {
    var text: Text?
    public init(_ text: Text?) { self.text = text }
    public var body: Never { fatalError("OptionalText") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        if let text { return text.renderTree(ctx) }
        return SceneNode(id: ctx.path, kind: "empty")
    }
}

public struct ContentUnavailableView<LabelView: View, Description: View, Actions: View>: View {
    var label: LabelView
    var description: Description
    var actions: Actions
    var title: String
    public init(_ title: String, systemImage: String, description: Text? = nil) where LabelView == Label<Text, Image>, Description == OptionalText, Actions == EmptyView {
        self.label = Label(title, systemImage: systemImage)
        self.description = OptionalText(description)
        self.actions = EmptyView()
        self.title = title
    }
    public init(@ViewBuilder label: () -> LabelView, @ViewBuilder description: () -> Description, @ViewBuilder actions: () -> Actions) {
        self.label = label()
        self.description = description()
        self.actions = actions()
        self.title = ""
    }
    public var body: Never { fatalError("ContentUnavailableView") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var children = [label.renderTree(ctx.child(0))]
        children.append(description.renderTree(ctx.child(1)))
        children.append(actions.renderTree(ctx.child(2)))
        var props = SceneProps()
        props.view = "ContentUnavailableView"
        props.title = title
        props.color = Color.secondary.resolve(ctx.env.colorScheme)
        return SceneNode(id: ctx.path, kind: "contentUnavailable", props: props, children: children)
    }
}

public struct DisclosureGroup<Label: View, Content: View>: View {
    var label: Label
    var content: Content
    var isExpanded: Binding<Bool>?
    var title: String
    public init(_ title: String, @ViewBuilder content: () -> Content) where Label == Text {
        self.label = Text(title)
        self.content = content()
        self.isExpanded = nil
        self.title = title
    }
    public init(_ title: String, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content) where Label == Text {
        self.label = Text(title)
        self.content = content()
        self.isExpanded = isExpanded
        self.title = title
    }
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.label = label()
        self.content = content()
        self.isExpanded = nil
        self.title = ""
    }
    public var body: Never { fatalError("DisclosureGroup") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let expanded: Bool
        if let isExpanded {
            expanded = isExpanded.wrappedValue
            let binding = isExpanded
            ctx.session.actions[ctx.path] = { binding.wrappedValue.toggle() }
            ctx.session.boolSetters[ctx.path] = { binding.wrappedValue = $0 }
        } else {
            let key = ctx.path + ".expanded"
            if ctx.session.boxes[key] == nil { ctx.session.boxes[key] = false }
            expanded = (ctx.session.boxes[key] as? Bool) ?? false
            ctx.session.actions[ctx.path] = {
                let current = (ctx.session.boxes[key] as? Bool) ?? false
                ctx.session.boxes[key] = !current
            }
        }
        var children = [label.renderTree(ctx.child("label"))]
        if expanded {
            children.append(contentsOf: flattenNodes(content.renderTree(ctx.child("content"))))
        }
        var props = SceneProps()
        props.view = "DisclosureGroup"
        props.title = title
        props.expanded = expanded
        props.action = "tap"
        return SceneNode(id: ctx.path, kind: "disclosureGroup", props: props, children: children)
    }
}

public struct TabItemMod<Content: View, Item: View>: View {
    var content: Content
    var item: Item
    public var body: Never { fatalError("TabItemMod") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var node = content.renderTree(ctx)
        let itemNode = item.renderTree(ctx.child("tabItem"))
        node.props.title = itemNode.props.text ?? node.props.title
        node.props.tag = node.props.tag ?? ctx.path
        return node
    }
}

public struct TabView<Selection: Hashable, Content: View>: View {
    var selection: Binding<Selection>?
    var content: Content
    public init(@ViewBuilder content: () -> Content) where Selection == Int {
        self.selection = nil
        self.content = content()
    }
    public init(selection: Binding<Selection>?, @ViewBuilder content: () -> Content) {
        self.selection = selection
        self.content = content()
    }
    public var body: Never { fatalError("TabView") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        let pages = flattenNodes(built)
        var tabs: [SceneOption] = []
        for (index, page) in pages.enumerated() {
            let tag = page.props.tag ?? String(index)
            let label = page.props.title ?? page.props.text ?? "Tab \(index + 1)"
            tabs.append(SceneOption(tag: tag, label: label))
        }
        let selected: String
        if let selection {
            selected = tagString(selection.wrappedValue)
            let binding = selection
            ctx.session.selectSetters[ctx.path] = { any in
                let wanted = (any.base as? String) ?? tagString(any)
                if let match = pages.first(where: { ($0.props.tag ?? "") == wanted }) {
                    if let value = match.props.tag as? Selection {
                        binding.wrappedValue = value
                    }
                }
                if Selection.self == Int.self, let number = Int(wanted), let value = number as? Selection {
                    binding.wrappedValue = value
                }
                if Selection.self == String.self, let value = wanted as? Selection {
                    binding.wrappedValue = value
                }
            }
        } else {
            let key = ctx.path + ".tab"
            if ctx.session.boxes[key] == nil { ctx.session.boxes[key] = tabs.first?.tag ?? "0" }
            selected = (ctx.session.boxes[key] as? String) ?? tabs.first?.tag ?? "0"
            ctx.session.selectSetters[ctx.path] = { any in
                ctx.session.boxes[key] = (any.base as? String) ?? tagString(any)
            }
        }
        var shown = pages.first
        if let match = pages.enumerated().first(where: { index, page in
            (page.props.tag ?? String(index)) == selected
        }) {
            shown = match.element
        }
        var props = SceneProps()
        props.view = "TabView"
        props.tabs = tabs
        props.selected = selected
        props.style = ctx.env.tabStyle
        props.fill = Color.systemBackground.resolve(ctx.env.colorScheme)
        props.bar = Color.secondarySystemBackground.resolve(ctx.env.colorScheme)
        return SceneNode(id: ctx.path, kind: "tabView", props: props, children: shown.map { [$0] } ?? [])
    }
}

public struct Tab<Value: Hashable, Content: View, LabelView: View>: View {
    var value: Value
    var content: Content
    var label: LabelView
    public init(_ title: String, systemImage: String, value: Value, @ViewBuilder content: () -> Content) where LabelView == Label<Text, Image> {
        self.value = value
        self.content = content()
        self.label = Label(title, systemImage: systemImage)
    }
    public init(value: Value, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> LabelView) {
        self.value = value
        self.content = content()
        self.label = label()
    }
    public var body: Never { fatalError("Tab") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var node = content.renderTree(ctx)
        let item = label.renderTree(ctx.child("label"))
        node.props.title = item.props.text ?? collectText(item)
        node.props.tag = tagString(value)
        return node
    }
}

func collectText(_ node: SceneNode) -> String? {
    if let text = node.props.text, !text.isEmpty { return text }
    for child in node.children {
        if let text = collectText(child) { return text }
    }
    return nil
}

public struct NavigationSplitView<Sidebar: View, Content: View, Detail: View>: View {
    var sidebar: Sidebar
    var content: Content
    var detail: Detail
    public init(@ViewBuilder sidebar: () -> Sidebar, @ViewBuilder detail: () -> Detail) where Content == EmptyView {
        self.sidebar = sidebar()
        self.content = EmptyView()
        self.detail = detail()
    }
    public init(@ViewBuilder sidebar: () -> Sidebar, @ViewBuilder content: () -> Content, @ViewBuilder detail: () -> Detail) {
        self.sidebar = sidebar()
        self.content = content()
        self.detail = detail()
    }
    public var body: Never { fatalError("NavigationSplitView") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var children = [sidebar.renderTree(ctx.child("sidebar"))]
        if Content.self != EmptyView.self {
            children.append(content.renderTree(ctx.child("content")))
        }
        children.append(detail.renderTree(ctx.child("detail")))
        var props = SceneProps()
        props.view = "NavigationSplitView"
        props.spacing = 1
        return SceneNode(id: ctx.path, kind: "hstack", props: props, children: children)
    }
}

public struct ControlGroup<Content: View>: View {
    var content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: Never { fatalError("ControlGroup") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        var props = SceneProps()
        props.view = "ControlGroup"
        props.spacing = 8
        return SceneNode(id: ctx.path, kind: "hstack", props: props, children: flattenNodes(built))
    }
}

public struct Canvas: View {
    public init(opaque: Bool = false, colorMode: Int = 0, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) {
        _ = opaque
        _ = colorMode
        _ = rendersAsynchronously
        _ = renderer
    }
    public var body: Never { fatalError("Canvas") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "Canvas"
        props.fill = Color.secondarySystemBackground.resolve(ctx.env.colorScheme)
        props.shape = "rect"
        return SceneNode(id: ctx.path, kind: "shape", props: props)
    }
}

public struct GraphicsContext {}

public struct TimelineView<Schedule, Content: View>: View {
    var content: (Date) -> Content
    public init(_ schedule: Schedule, @ViewBuilder content: @escaping (TimelineViewDefaultContext) -> Content) where Schedule == EveryMinuteTimelineSchedule {
        self.content = { _ in content(TimelineViewDefaultContext(date: Date())) }
    }
    public var body: Never { fatalError("TimelineView") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        content(Date()).renderTree(ctx)
    }
}

public struct TimelineViewDefaultContext {
    public var date: Date
}

public struct EveryMinuteTimelineSchedule {}

extension TimelineView where Schedule == EveryMinuteTimelineSchedule {
    public static var everyMinute: EveryMinuteTimelineSchedule { EveryMinuteTimelineSchedule() }
}

public struct ScrollViewProxy {
    public func scrollTo<ID: Hashable>(_ id: ID, anchor: UnitPoint? = nil) {
        _ = id
        _ = anchor
    }
}

public struct ScrollViewReader<Content: View>: View {
    var content: (ScrollViewProxy) -> Content
    public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> Content) {
        self.content = content
    }
    public var body: Never { fatalError("ScrollViewReader") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        content(ScrollViewProxy()).renderTree(ctx)
    }
}

public protocol TabViewStyle {}
public struct DefaultTabViewStyle: TabViewStyle {}
public struct PageTabViewStyle: TabViewStyle {}
extension TabViewStyle where Self == DefaultTabViewStyle {
    public static var automatic: DefaultTabViewStyle { DefaultTabViewStyle() }
}
extension TabViewStyle where Self == PageTabViewStyle {
    public static var page: PageTabViewStyle { PageTabViewStyle() }
}
