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
    public func sheet<C: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> C) -> some View {
        SheetMod(content: self, isPresented: isPresented, onDismiss: onDismiss, cover: content)
    }
    public func toolbar<C: ToolbarContent>(@ToolbarContentBuilder content: () -> C) -> some View {
        ToolbarContentMod(content: self, bar: content())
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
    public func environment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>, _ value: V) -> some View {
        Tweaked(content: self, tweak: { ctx in
            ctx.env[keyPath: keyPath] = value
        }, finish: { _, _ in })
    }
    public func environmentObject<T: AnyObject>(_ object: T) -> some View {
        environment(object)
    }
    public func foregroundColor(_ color: Color) -> some View {
        foregroundStyle(color)
    }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> some View {
        foregroundStyle(colorFromStyle(style))
    }
    public func background<S: ShapeStyle>(_ style: S) -> some View {
        background(colorFromStyle(style))
    }
    public func background<S: ShapeStyle>(_ style: S, ignoresSafeAreaEdges edges: Edge.Set = .all) -> some View {
        _ = edges
        return background(colorFromStyle(style))
    }
    public func blur(radius: CGFloat, opaque: Bool = false) -> some View {
        _ = opaque
        return Tweaked(content: self, tweak: { _ in }, finish: { node, _ in
            var mod = SceneMod(type: "blur")
            mod.blur = radius
            node.mods.append(mod)
        })
    }
    public func scaleEffect(_ scale: CGFloat, anchor: UnitPoint = .center) -> some View {
        _ = anchor
        return Tweaked(content: self, tweak: { _ in }, finish: { node, _ in
            var mod = SceneMod(type: "scaleEffect")
            mod.scale = scale
            node.mods.append(mod)
        })
    }
    public func rotationEffect(_ angle: Angle, anchor: UnitPoint = .center) -> some View {
        _ = anchor
        return Tweaked(content: self, tweak: { _ in }, finish: { node, _ in
            var mod = SceneMod(type: "rotationEffect")
            mod.angle = angle.radians
            node.mods.append(mod)
        })
    }
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, _ in
            var mod = SceneMod(type: "offset")
            mod.x = x
            mod.y = y
            node.mods.append(mod)
        })
    }
    public func position(x: CGFloat, y: CGFloat) -> some View {
        offset(x: x, y: y)
    }
    public func zIndex(_ value: Double) -> some View {
        _ = value
        return self
    }
    public func clipped(antialiased: Bool = false) -> some View {
        _ = antialiased
        return Tweaked(content: self, tweak: { _ in }, finish: { node, _ in
            let mod = SceneMod(type: "clipped")
            node.mods.append(mod)
        })
    }
    public func mask<Mask: View>(alignment: Alignment = .center, @ViewBuilder _ mask: () -> Mask) -> some View {
        _ = alignment
        _ = mask
        return self
    }
    public func ignoresSafeArea(_ regions: Int = 0, edges: Edge.Set = .all) -> some View {
        _ = regions
        _ = edges
        return self
    }
    public func safeAreaInset<V: View>(edge: VerticalEdge, alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> V) -> some View {
        let inset = content()
        let gap = spacing.map { Double($0) }
        if edge == .top {
            return AnyView(VStack(alignment: alignment, spacing: gap) { inset; self })
        }
        return AnyView(VStack(alignment: alignment, spacing: gap) { self; inset })
    }
    public func safeAreaInset<V: View>(edge: HorizontalEdge, alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> V) -> some View {
        let inset = content()
        let gap = spacing.map { Double($0) }
        if edge == .leading {
            return AnyView(HStack(alignment: alignment, spacing: gap) { inset; self })
        }
        return AnyView(HStack(alignment: alignment, spacing: gap) { self; inset })
    }
    public func aspectRatio(_ ratio: CGFloat? = nil, contentMode: Int = 0) -> some View {
        _ = ratio
        _ = contentMode
        return self
    }
    public func fixedSize(horizontal: Bool = true, vertical: Bool = true) -> some View {
        _ = horizontal
        _ = vertical
        return self
    }
    public func layoutPriority(_ value: Double) -> some View {
        _ = value
        return self
    }
    public func truncationMode(_ mode: Int) -> some View {
        _ = mode
        return self
    }
    public func kerning(_ value: CGFloat) -> some View {
        _ = value
        return self
    }
    public func tracking(_ value: CGFloat) -> some View {
        _ = value
        return self
    }
    public func monospaced(_ active: Bool = true) -> some View {
        _ = active
        return self
    }
    public func monospacedDigit() -> some View {
        Tweaked(content: self, tweak: { ctx in
            var font = ctx.env.font ?? .body
            font.digitsAreMonospaced = true
            ctx.env.font = font
        }, finish: { _, _ in })
    }
    public func bold(_ isActive: Bool = true) -> some View {
        fontWeight(isActive ? .bold : .regular)
    }
    public func italic(_ isActive: Bool = true) -> some View {
        _ = isActive
        return self
    }
    public func underline(_ active: Bool = true, color: Color? = nil) -> some View {
        _ = active
        _ = color
        return self
    }
    public func strikethrough(_ active: Bool = true, color: Color? = nil) -> some View {
        _ = active
        _ = color
        return self
    }
    public func textSelection(_ select: Int = 0) -> some View {
        _ = select
        return self
    }
    public func redacted(reason: Int = 0) -> some View {
        _ = reason
        return self
    }
    public func onDisappear(_ action: @escaping () -> Void) -> some View {
        _ = action
        return self
    }
    public func onLongPressGesture(minimumDuration: Double = 0.5, perform action: @escaping () -> Void) -> some View {
        _ = minimumDuration
        return onTapGesture(perform: action)
    }
    public func gesture<T>(_ gesture: T) -> some View {
        _ = gesture
        return self
    }
    public func animation<V: Equatable>(_ animation: Int?, value: V) -> some View {
        _ = animation
        _ = value
        return self
    }
    public func transition(_ transition: Int) -> some View {
        _ = transition
        return self
    }
    public func accessibilityHint(_ hint: String) -> some View {
        accessibilityLabel(hint)
    }
    public func accessibilityValue(_ value: String) -> some View {
        accessibilityLabel(value)
    }
    public func accessibilityHidden(_ hidden: Bool) -> some View {
        _ = hidden
        return self
    }
    public func accessibilityIdentifier(_ identifier: String) -> some View {
        accessibilityLabel(identifier)
    }
    public func listStyle(_ style: Int = 0) -> some View {
        _ = style
        return self
    }
    public func listRowInsets(_ insets: EdgeInsets?) -> some View {
        _ = insets
        return self
    }
    public func listRowSeparator(_ visibility: Int = 0) -> some View {
        _ = visibility
        return self
    }
    public func listRowBackground<V: View>(_ view: V?) -> some View {
        _ = view
        return self
    }
    public func scrollContentBackground(_ visibility: Int = 0) -> some View {
        _ = visibility
        return self
    }
    public func scrollIndicators(_ visibility: Int = 0) -> some View {
        _ = visibility
        return self
    }
    public func presentationDetents(_ detents: [Int]) -> some View {
        _ = detents
        return self
    }
    public func presentationDragIndicator(_ visibility: Int = 0) -> some View {
        _ = visibility
        return self
    }
    public func keyboardType(_ type: Int = 0) -> some View {
        _ = type
        return self
    }
    public func textInputAutocapitalization(_ style: Int = 0) -> some View {
        _ = style
        return self
    }
    public func autocorrectionDisabled(_ disable: Bool = true) -> some View {
        _ = disable
        return self
    }
    public func submitLabel(_ label: Int = 0) -> some View {
        _ = label
        return self
    }
    public func onSubmit(_ action: @escaping () -> Void) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, ctx in
            ctx.session.actions[node.id] = action
        })
    }
    public func focused<Value: Hashable>(_ binding: Binding<Value>, equals value: Value) -> some View {
        _ = binding
        _ = value
        return self
    }
    public func focused(_ condition: Binding<Bool>) -> some View {
        _ = condition
        return self
    }
    public func toggleStyle<S: ToggleStyle>(_ style: S) -> some View {
        let name = toggleStyleName(style)
        return Tweaked(content: self, tweak: { ctx in ctx.env.toggleStyle = name }, finish: { _, _ in })
    }
    public func tabViewStyle<S: TabViewStyle>(_ style: S) -> some View {
        let name = style is PageTabViewStyle ? "page" : "automatic"
        return Tweaked(content: self, tweak: { ctx in ctx.env.tabStyle = name }, finish: { _, _ in })
    }
    public func buttonStyle<S: ButtonStyle>(_ style: S) -> some View {
        let name = buttonStyleNameFromButtonStyle(style)
        return Tweaked(content: self, tweak: { ctx in ctx.env.buttonStyle = name }, finish: { _, _ in })
    }
    public func controlSize(_ size: ControlSize) -> some View {
        _ = size
        return self
    }
    public func preferredColorScheme(_ scheme: ColorScheme?) -> some View {
        Tweaked(content: self, tweak: { ctx in
            if let scheme { ctx.env.colorScheme = scheme }
        }, finish: { _, _ in })
    }
    public func dynamicTypeSize(_ size: DynamicTypeSize) -> some View {
        Tweaked(content: self, tweak: { ctx in ctx.env.dynamicTypeSize = size }, finish: { _, _ in })
    }
    public func modifier<M: ViewModifier>(_ modifier: M) -> some View {
        ModifiedContent(content: self, modifier: modifier)
    }
    public func preference<K: PreferenceKey>(key: K.Type, value: K.Value) -> some View {
        PreferenceStore.values[ObjectIdentifier(K.self)] = value
        return self
    }
    public func onPreferenceChange<K: PreferenceKey>(_ key: K.Type, perform action: @escaping (K.Value) -> Void) -> some View {
        let value = PreferenceStore.values[ObjectIdentifier(K.self)] as? K.Value ?? K.defaultValue
        action(value)
        return self
    }
    public func containerRelativeFrame(_ axes: Axis.Set, alignment: Alignment = .center) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, _ in
            var mod = SceneMod(type: "frame")
            if axes.contains(.horizontal) { mod.maxWidth = 100000 }
            if axes.contains(.vertical) { mod.maxHeight = 100000 }
            mod.alignment = alignment.horizontal.name
            node.mods.append(mod)
        })
    }
    public func contextMenu<M: View>(@ViewBuilder menuItems: () -> M) -> some View {
        _ = menuItems
        return self
    }
    public func swipeActions<C: View>(edge: HorizontalAlignment = .trailing, allowsFullSwipe: Bool = true, @ViewBuilder content: () -> C) -> some View {
        _ = edge
        _ = allowsFullSwipe
        _ = content
        return self
    }
    public func contentShape<S: Shape>(_ shape: S) -> some View {
        _ = shape
        return self
    }
    public func allowsHitTesting(_ enabled: Bool) -> some View {
        _ = enabled
        return self
    }
    public func matchedGeometryEffect<ID: Hashable>(id: ID, in namespace: Namespace.ID) -> some View {
        _ = id
        _ = namespace
        return self
    }
    public func sensoryFeedback<T: Equatable>(_ feedback: Int, trigger: T) -> some View {
        _ = feedback
        _ = trigger
        return self
    }
    public func blendMode(_ mode: Int) -> some View {
        _ = mode
        return self
    }
    public func compositingGroup() -> some View { self }
    public func drawingGroup() -> some View { self }
    public func badge(_ count: Int) -> some View {
        _ = count
        return self
    }
    public func badge(_ label: String) -> some View {
        _ = label
        return self
    }
    public func navigationBarTitleDisplayMode(_ mode: NavigationBarItem.TitleDisplayMode) -> some View {
        _ = mode
        return self
    }
    public func toolbarBackground(_ visibility: Int, for bars: Int = 0) -> some View {
        _ = visibility
        _ = bars
        return self
    }
    public func toolbarColorScheme(_ scheme: ColorScheme?, for bars: Int = 0) -> some View {
        _ = scheme
        _ = bars
        return self
    }
    public func searchable(text: Binding<String>, placement: Int = 0, prompt: String = "Search") -> some View {
        _ = placement
        return SearchMod(content: self, text: text, prompt: prompt)
    }
    public func refreshable(action: @escaping () async -> Void) -> some View {
        Tweaked(content: self, tweak: { _ in }, finish: { node, ctx in
            if ctx.session.markOnce(node.id + "/refresh") {
                Task { await action() }
            }
        })
    }
    public func alert<A: View, M: View>(_ title: String, isPresented: Binding<Bool>, @ViewBuilder actions: @escaping () -> A, @ViewBuilder message: @escaping () -> M) -> some View {
        AlertMod(content: self, title: title, isPresented: isPresented, actions: actions, message: message)
    }
    public func alert<A: View>(_ title: String, isPresented: Binding<Bool>, @ViewBuilder actions: @escaping () -> A) -> some View {
        AlertMod(content: self, title: title, isPresented: isPresented, actions: actions, message: { EmptyView() })
    }
    public func confirmationDialog<A: View, M: View>(_ title: String, isPresented: Binding<Bool>, @ViewBuilder actions: @escaping () -> A, @ViewBuilder message: @escaping () -> M) -> some View {
        DialogMod(content: self, title: title, isPresented: isPresented, actions: actions, message: message)
    }
    public func confirmationDialog<A: View>(_ title: String, isPresented: Binding<Bool>, @ViewBuilder actions: @escaping () -> A) -> some View {
        DialogMod(content: self, title: title, isPresented: isPresented, actions: actions, message: { EmptyView() })
    }
    public func popover<C: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> C) -> some View {
        CoverMod(content: self, isPresented: isPresented, cover: content, kind: "popover")
    }
    public func fullScreenCover<C: View>(isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> C) -> some View {
        _ = onDismiss
        return CoverMod(content: self, isPresented: isPresented, cover: content, kind: "cover")
    }
    public func sheet<Item: Identifiable, C: View>(item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> C) -> some View {
        _ = onDismiss
        return ItemSheetMod(content: self, item: item, cover: content)
    }
    public func navigationDestination<Data: Hashable, D: View>(for data: Data.Type, @ViewBuilder destination: @escaping (Data) -> D) -> some View {
        _ = data
        return DataDestinationMod(content: self, destination: destination)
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
