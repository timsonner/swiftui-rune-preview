extension View {
    public func padding(_ length: CGFloat = 16) -> some View {
        padding(Edge.Set.all, length)
    }
    public func padding(_ edges: Edge.Set, _ length: CGFloat? = nil) -> some View {
        let amount = length ?? 16
        return Tweaked(content: self, tweak: { _ in }, finish: { node, _ in
            var mod = SceneMod(type: "padding")
            mod.amount = amount
            mod.edges = edges.names
            node.mods.append(mod)
        })
    }
    public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View {
        frame(minWidth: nil, idealWidth: width, maxWidth: width, minHeight: nil, idealHeight: height, maxHeight: height, alignment: alignment)
    }
    public func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, _ in
            var mod = SceneMod(type: "frame")
            mod.width = layoutLength(idealWidth)
            mod.height = layoutLength(idealHeight)
            mod.minWidth = layoutLength(minWidth)
            mod.maxWidth = layoutLength(maxWidth)
            mod.minHeight = layoutLength(minHeight)
            mod.maxHeight = layoutLength(maxHeight)
            mod.alignment = alignment.horizontal.name
            node.mods.append(mod)
        })
    }
    public func background(_ color: Color) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, ctx in
            var mod = SceneMod(type: "background")
            mod.color = color.resolve(ctx.env.colorScheme)
            node.mods.append(mod)
        })
    }
    public func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View {
        ZStack(alignment: alignment) { content(); self }
    }
    public func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View {
        ZStack(alignment: alignment) { self; content() }
    }
    public func foregroundStyle(_ color: Color) -> some View {
        Tweaked(content: self, tweak: { ctx in ctx.env.foreground = color }, finish: { node, ctx in
            var mod = SceneMod(type: "foreground")
            mod.color = color.resolve(ctx.env.colorScheme)
            node.mods.append(mod)
        })
    }
    public func opacity(_ value: Double) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, _ in
            var mod = SceneMod(type: "opacity")
            mod.opacity = value
            node.mods.append(mod)
        })
    }
    public func cornerRadius(_ radius: CGFloat) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, _ in
            var mod = SceneMod(type: "cornerRadius")
            mod.radius = radius
            node.mods.append(mod)
        })
    }
    public func clipShape<S: Shape>(_ shape: S, style: FillStyle = FillStyle()) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, _ in
            var mod = SceneMod(type: "clipShape")
            mod.shape = shape.shapeName
            mod.radius = shape.shapeRadius
            node.mods.append(mod)
        })
    }
    public func shadow(color: Color = Color.black.opacity(0.33), radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, ctx in
            var mod = SceneMod(type: "shadow")
            mod.color = color.resolve(ctx.env.colorScheme)
            mod.blur = radius
            mod.x = x
            mod.y = y
            node.mods.append(mod)
        })
    }
    public func border(_ color: Color, width: CGFloat = 1) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, ctx in
            var mod = SceneMod(type: "border")
            mod.color = color.resolve(ctx.env.colorScheme)
            mod.width = width
            node.mods.append(mod)
        })
    }
    public func tint(_ color: Color) -> some View {
        Tweaked(content: self, tweak: { ctx in ctx.env.tint = color }, finish: { node, ctx in
            var mod = SceneMod(type: "tint")
            mod.color = color.resolve(ctx.env.colorScheme)
            node.mods.append(mod)
        })
    }
    public func disabled(_ disabled: Bool) -> some View {
        Tweaked(content: self, tweak: { ctx in if disabled { ctx.env.isEnabled = false } }, finish: { node, _ in
            if disabled {
                var mod = SceneMod(type: "disabled")
                mod.hidden = false
                node.mods.append(mod)
                node.props.disabled = true
            }
        })
    }
    public func hidden(_ hidden: Bool = true) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, _ in
            if hidden {
                var mod = SceneMod(type: "hidden")
                mod.hidden = true
                node.mods.append(mod)
            }
        })
    }
    public func font(_ font: Font) -> some View {
        Tweaked(content: self, tweak: { ctx in ctx.env.font = font }, finish: { _, _ in })
    }
    public func fontWeight(_ weight: Font.Weight) -> some View {
        Tweaked(content: self, tweak: { ctx in
            var font = ctx.env.font ?? .body
            font.weight = weight.value
            ctx.env.font = font
        }, finish: { _, _ in })
    }
    public func lineLimit(_ limit: Int?) -> some View {
        Tweaked(content: self, tweak: { ctx in ctx.env.lineLimit = limit }, finish: { _, _ in })
    }
    public func multilineTextAlignment(_ alignment: TextAlignment) -> some View {
        Tweaked(content: self, tweak: { ctx in ctx.env.textAlignment = alignment }, finish: { _, _ in })
    }
    public func buttonStyle<S: PrimitiveButtonStyle>(_ style: S) -> some View {
        let name = buttonStyleName(style)
        return Tweaked(content: self, tweak: { ctx in ctx.env.buttonStyle = name }, finish: { _, _ in })
    }
    public func pickerStyle<S: PickerStyle>(_ style: S) -> some View {
        let name = pickerStyleName(style)
        return Tweaked(content: self, tweak: { ctx in ctx.env.pickerStyle = name }, finish: { _, _ in })
    }
    public func onTapGesture(count: Int = 1, perform action: @escaping () -> Void) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, ctx in
            ctx.session.actions[node.id] = action
        })
    }
    public func onAppear(_ action: @escaping () -> Void) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, ctx in
            if ctx.session.markOnce(node.id + "/appear") { action() }
        })
    }
    public func task(_ action: @escaping () async -> Void) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, ctx in
            if ctx.session.markOnce(node.id + "/task") {
                Task { await action() }
            }
        })
    }
    public func onChange<V: Equatable>(of value: V, perform action: @escaping (V) -> Void) -> some View {
        onChange(of: value, initial: false, action)
    }
    public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping (V) -> Void) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, ctx in
            let key = node.id + "/change"
            if let old = ctx.session.previous[key] as? V {
                if old != value { action(value) }
            } else if initial {
                action(value)
            }
            ctx.session.previous[key] = value
        })
    }
    public func id<H: Hashable>(_ id: H) -> some View {
        let token = tagString(id)
        return Tweaked(content: self, tweak: { ctx in ctx.path += "/id-" + token }, finish: { _, _ in })
    }
    public func accessibilityLabel(_ label: String) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, _ in
            var mod = SceneMod(type: "accessibilityLabel")
            mod.label = label
            node.mods.append(mod)
        })
    }
    public func navigationTitle(_ title: String) -> some View {
        Tweaked(content: self, tweak: { ctx in
            if let nav = ctx.navID { ctx.session.navTitle[nav] = title }
        }, finish: { node, _ in
            node.props.navTitle = title
            var mod = SceneMod(type: "navigationTitle")
            mod.title = title
            node.mods.append(mod)
        })
    }
    public func navigationDestination<D: View>(isPresented: Binding<Bool>, @ViewBuilder destination: @escaping () -> D) -> some View {
        DestinationMod(content: self, isPresented: isPresented, destination: destination)
    }
    public func navigationDestination<Data: Hashable, D: View>(for data: Data.Type, @ViewBuilder destination: @escaping (Data) -> D) -> some View {
        self
    }
    public func sheet<C: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> C) -> some View {
        SheetMod(content: self, isPresented: isPresented, onDismiss: onDismiss, cover: content)
    }
    public func toolbar<C: View>(@ViewBuilder content: () -> C) -> some View {
        ToolbarMod(content: self, bar: content())
    }
    public func tag<V: Hashable>(_ tag: V) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, ctx in
            let label = node.props.text ?? tagString(tag)
            node.props.tag = tagString(tag)
            if ctx.session.collectingOptions {
                ctx.session.optionBuffer.append(PickerOption(tag: tagString(tag), label: label, value: AnyHashable(tag)))
            }
        })
    }
    public func environment<T: AnyObject>(_ object: T) -> some View {
        Tweaked(content: self, tweak: { ctx in
            ctx.env.objects[ObjectIdentifier(T.self)] = object
        }, finish: { _, _ in })
    }
}

struct DestinationMod<Content: View, Dest: View>: View {
    var content: Content
    var isPresented: Binding<Bool>
    var destination: () -> Dest
    var body: Never { fatalError("DestinationMod") }
    func renderTree(_ ctx: RenderContext) -> SceneNode {
        let presented = isPresented
        if presented.wrappedValue, let nav = ctx.navID {
            ctx.session.cover[nav] = { child in self.destination().renderTree(child) }
            ctx.session.navPopExtra[nav] = { presented.wrappedValue = false }
        }
        return content.renderTree(ctx)
    }
}

struct SheetMod<Content: View, Cover: View>: View {
    var content: Content
    var isPresented: Binding<Bool>
    var onDismiss: (() -> Void)?
    var cover: () -> Cover
    var body: Never { fatalError("SheetMod") }
    func renderTree(_ ctx: RenderContext) -> SceneNode {
        var node = content.renderTree(ctx)
        let presented = isPresented
        if presented.wrappedValue {
            var sheetCtx = ctx.child("sheet")
            sheetCtx.env.dismiss = DismissAction {
                presented.wrappedValue = false
                self.onDismiss?()
            }
            let coverNode = cover().renderTree(sheetCtx)
            var props = SceneProps()
            props.fill = Color.systemBackground.resolve(ctx.env.colorScheme)
            props.action = "dismissSheet"
            let sheet = SceneNode(id: ctx.path + "/sheet", kind: "sheet", props: props, children: [coverNode])
            ctx.session.actions[sheet.id] = {
                presented.wrappedValue = false
                self.onDismiss?()
            }
            node.children.append(sheet)
        }
        return node
    }
}

struct ToolbarMod<Content: View, Bar: View>: View {
    var content: Content
    var bar: Bar
    var body: Never { fatalError("ToolbarMod") }
    func renderTree(_ ctx: RenderContext) -> SceneNode {
        var node = content.renderTree(ctx)
        let barNode = bar.renderTree(ctx.child("toolbar"))
        var props = SceneProps()
        props.view = "Toolbar"
        node.children.append(SceneNode(id: ctx.path + "/toolbar", kind: "toolbar", props: props, children: flattenNodes(barNode)))
        return node
    }
}

public struct ToolbarItem<Content: View>: View {
    var content: Content
    public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {
        self.content = content()
    }
    public var body: Never { fatalError("ToolbarItem") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode { content.renderTree(ctx) }
}

public struct ToolbarItemPlacement {
    public static let automatic = ToolbarItemPlacement()
    public static let navigation = ToolbarItemPlacement()
    public static let primaryAction = ToolbarItemPlacement()
    public static let cancellationAction = ToolbarItemPlacement()
    public static let confirmationAction = ToolbarItemPlacement()
    public static let topBarLeading = ToolbarItemPlacement()
    public static let topBarTrailing = ToolbarItemPlacement()
}
