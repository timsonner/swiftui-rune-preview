import Foundation

public protocol ToolbarContent {
    func renderToolbar(_ ctx: RenderContext) -> SceneNode
}

extension EmptyView: ToolbarContent {
    public func renderToolbar(_ ctx: RenderContext) -> SceneNode {
        SceneNode(id: ctx.path, kind: "empty")
    }
}

extension ToolbarItem: ToolbarContent {
    public func renderToolbar(_ ctx: RenderContext) -> SceneNode {
        renderTree(ctx)
    }
}

public struct ToolbarItemGroup<Content: View>: ToolbarContent, View {
    var content: Content
    public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {
        self.content = content()
        _ = placement
    }
    public var body: Never { fatalError("ToolbarItemGroup") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        content.renderTree(ctx)
    }
    public func renderToolbar(_ ctx: RenderContext) -> SceneNode {
        content.renderTree(ctx)
    }
}

@resultBuilder
public struct ToolbarContentBuilder {
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<C0: ToolbarContent>(_ c0: C0) -> C0 { c0 }
    public static func buildBlock<C0: ToolbarContent, C1: ToolbarContent>(_ c0: C0, _ c1: C1) -> ToolbarPair<C0, C1> { ToolbarPair(c0, c1) }
    public static func buildBlock<C0: ToolbarContent, C1: ToolbarContent, C2: ToolbarContent>(_ c0: C0, _ c1: C1, _ c2: C2) -> ToolbarTriple<C0, C1, C2> { ToolbarTriple(c0, c1, c2) }
}

public struct ToolbarPair<A: ToolbarContent, B: ToolbarContent>: ToolbarContent, View {
    var a: A
    var b: B
    public init(_ a: A, _ b: B) { self.a = a; self.b = b }
    public var body: Never { fatalError("ToolbarPair") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        SceneNode(id: ctx.path, kind: "group", children: flattenToolbar(a.renderToolbar(ctx.child(0))) + flattenToolbar(b.renderToolbar(ctx.child(1))))
    }
    public func renderToolbar(_ ctx: RenderContext) -> SceneNode { renderTree(ctx) }
}

public struct ToolbarTriple<A: ToolbarContent, B: ToolbarContent, C: ToolbarContent>: ToolbarContent, View {
    var a: A
    var b: B
    var c: C
    public init(_ a: A, _ b: B, _ c: C) { self.a = a; self.b = b; self.c = c }
    public var body: Never { fatalError("ToolbarTriple") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        SceneNode(id: ctx.path, kind: "group", children: flattenToolbar(a.renderToolbar(ctx.child(0))) + flattenToolbar(b.renderToolbar(ctx.child(1))) + flattenToolbar(c.renderToolbar(ctx.child(2))))
    }
    public func renderToolbar(_ ctx: RenderContext) -> SceneNode { renderTree(ctx) }
}

func flattenToolbar(_ node: SceneNode) -> [SceneNode] {
    if node.kind == "group" || node.kind == "empty" { return node.children.flatMap(flattenToolbar) }
    return [node]
}

extension ToolbarItemPlacement {
    public static let bottomBar = ToolbarItemPlacement()
    public static let principal = ToolbarItemPlacement()
    public static let secondaryAction = ToolbarItemPlacement()
    public static let status = ToolbarItemPlacement()
    public static let navigationBarLeading = ToolbarItemPlacement()
    public static let navigationBarTrailing = ToolbarItemPlacement()
}

public enum NavigationBarItem {
    public enum TitleDisplayMode { case automatic, inline, large }
}

public struct AlertMod<Content: View, Actions: View, Message: View>: View {
    var content: Content
    var title: String
    var isPresented: Binding<Bool>
    var actions: () -> Actions
    var message: () -> Message
    public var body: Never { fatalError("AlertMod") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var node = content.renderTree(ctx)
        let presented = isPresented
        if presented.wrappedValue {
            var props = SceneProps()
            props.title = title
            props.fill = Color.systemBackground.resolve(ctx.env.colorScheme)
            props.action = "dismissSheet"
            var children = flattenNodes(actions().renderTree(ctx.child("alert-actions")))
            children.insert(Text(title).renderTree(ctx.child("alert-title")), at: 0)
            children.insert(contentsOf: flattenNodes(message().renderTree(ctx.child("alert-message"))), at: 1)
            let alert = SceneNode(id: ctx.path + "/alert", kind: "alert", props: props, children: children)
            ctx.session.actions[alert.id] = { presented.wrappedValue = false }
            node.children.append(alert)
        }
        return node
    }
}

public struct DialogMod<Content: View, Actions: View, Message: View>: View {
    var content: Content
    var title: String
    var isPresented: Binding<Bool>
    var actions: () -> Actions
    var message: () -> Message
    public var body: Never { fatalError("DialogMod") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var node = content.renderTree(ctx)
        let presented = isPresented
        if presented.wrappedValue {
            var props = SceneProps()
            props.title = title
            props.fill = Color.systemBackground.resolve(ctx.env.colorScheme)
            props.action = "dismissSheet"
            var children = flattenNodes(actions().renderTree(ctx.child("dialog-actions")))
            children.insert(Text(title).renderTree(ctx.child("dialog-title")), at: 0)
            let dialog = SceneNode(id: ctx.path + "/dialog", kind: "confirmationDialog", props: props, children: children)
            ctx.session.actions[dialog.id] = { presented.wrappedValue = false }
            node.children.append(dialog)
        }
        return node
    }
}

public struct CoverMod<Content: View, Cover: View>: View {
    var content: Content
    var isPresented: Binding<Bool>
    var cover: () -> Cover
    var kind: String
    public var body: Never { fatalError("CoverMod") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var node = content.renderTree(ctx)
        let presented = isPresented
        if presented.wrappedValue {
            var sheetCtx = ctx.child(kind)
            sheetCtx.env.dismiss = DismissAction { presented.wrappedValue = false }
            let coverNode = cover().renderTree(sheetCtx)
            var props = SceneProps()
            props.fill = Color.systemBackground.resolve(ctx.env.colorScheme)
            props.action = "dismissSheet"
            let sheet = SceneNode(id: ctx.path + "/" + kind, kind: kind, props: props, children: [coverNode])
            ctx.session.actions[sheet.id] = { presented.wrappedValue = false }
            node.children.append(sheet)
        }
        return node
    }
}

public struct ItemSheetMod<Item: Identifiable, Content: View, Cover: View>: View {
    var content: Content
    var item: Binding<Item?>
    var cover: (Item) -> Cover
    public var body: Never { fatalError("ItemSheetMod") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var node = content.renderTree(ctx)
        let binding = item
        if let value = binding.wrappedValue {
            let coverNode = cover(value).renderTree(ctx.child("sheet-item"))
            var props = SceneProps()
            props.fill = Color.systemBackground.resolve(ctx.env.colorScheme)
            props.action = "dismissSheet"
            let sheet = SceneNode(id: ctx.path + "/sheet", kind: "sheet", props: props, children: [coverNode])
            ctx.session.actions[sheet.id] = { binding.wrappedValue = nil }
            node.children.append(sheet)
        }
        return node
    }
}

public struct SearchMod<Content: View>: View {
    var content: Content
    var text: Binding<String>
    var prompt: String
    public var body: Never { fatalError("SearchMod") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var node = content.renderTree(ctx)
        let field = TextField(prompt.isEmpty ? "Search" : prompt, text: text).renderTree(ctx.child("search"))
        node.children.insert(field, at: 0)
        return node
    }
}

public struct ToolbarContentMod<Content: View, Bar: ToolbarContent>: View {
    var content: Content
    var bar: Bar
    public var body: Never { fatalError("ToolbarContentMod") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var node = content.renderTree(ctx)
        let barNode = bar.renderToolbar(ctx.child("toolbar"))
        var props = SceneProps()
        props.view = "Toolbar"
        node.children.append(SceneNode(id: ctx.path + "/toolbar", kind: "toolbar", props: props, children: flattenNodes(barNode)))
        return node
    }
}

public struct DataDestinationMod<Data: Hashable, Content: View, Dest: View>: View {
    var content: Content
    var destination: (Data) -> Dest
    public var body: Never { fatalError("DataDestinationMod") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        if let nav = ctx.navID {
            let dest = destination
            ctx.session.destinations[nav] = { any, child in
                if let value = any as? Data {
                    return dest(value).renderTree(child)
                }
                return Text(String(describing: any)).renderTree(child)
            }
        }
        return content.renderTree(ctx)
    }
}

extension View {
    public func tabItem<V: View>(@ViewBuilder _ label: () -> V) -> some View {
        TabItemMod(content: self, item: label())
    }
}
