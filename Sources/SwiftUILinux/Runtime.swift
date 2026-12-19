import Foundation

public struct PreviewConfig: Codable {
    public var preview: String?
    public var colorScheme: String?
    public var dynamicType: String?
    public var width: Double?
    public var height: Double?
    public var resourceDir: String?
    public init() {}
    public init(json: String) {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(PreviewConfig.self, from: data) else {
            self = PreviewConfig()
            return
        }
        self = decoded
    }
    public var scheme: ColorScheme { colorScheme == "dark" ? .dark : .light }
}

public struct DismissAction {
    var action: () -> Void
    public init(_ action: @escaping () -> Void = {}) { self.action = action }
    public func callAsFunction() { action() }
}

public struct EnvironmentValues {
    public var colorScheme: ColorScheme = .light
    public var isEnabled: Bool = true
    public var dynamicTypeSize: DynamicTypeSize = .large
    public var dismiss: DismissAction = DismissAction()
    public var font: Font?
    public var foreground: Color?
    public var tint: Color?
    public var textAlignment: TextAlignment = .leading
    public var lineLimit: Int?
    public var buttonStyle: String = "automatic"
    public var pickerStyle: String = "menu"
    public var toggleStyle: String = "switch"
    public var tabStyle: String = "automatic"
    public var objects: [ObjectIdentifier: Any] = [:]
    public var locale: Locale = Locale.current
    public var calendar: Calendar = Calendar.current
    public var timeZone: TimeZone = TimeZone.current
    public var horizontalSizeClass: UserInterfaceSizeClass? = .regular
    public var verticalSizeClass: UserInterfaceSizeClass? = .regular
    public var scenePhase: ScenePhase = .active
    public var editMode: EditMode = .inactive
    public var openURL: OpenURLAction = OpenURLAction()
    public var refresh: RefreshAction? = RefreshAction()
    public var custom: [ObjectIdentifier: Any] = [:]
    public init() {}
    public subscript<K: EnvironmentKey>(key: K.Type) -> K.Value {
        get { custom[ObjectIdentifier(K.self)] as? K.Value ?? K.defaultValue }
        set { custom[ObjectIdentifier(K.self)] = newValue }
    }
}

public struct RenderContext {
    public var path: String
    public var env: EnvironmentValues
    public var session: PreviewSession
    public var navID: String?
    public func child(_ component: String) -> RenderContext {
        var copy = self
        copy.path = path + "/" + component
        return copy
    }
    public func child(_ index: Int) -> RenderContext { child(String(index)) }
}

struct PickerOption {
    var tag: String
    var label: String
    var value: AnyHashable
}

struct NavItem {
    var render: (RenderContext) -> SceneNode
}

public enum ActiveRender {
    nonisolated(unsafe) static var session: PreviewSession?
    public nonisolated(unsafe) static var observationChanges: Int = 0
}

public protocol DynamicProperty: AnyObject {
    func bind(_ ctx: RenderContext, label: String)
}

@propertyWrapper
public final class State<Value>: DynamicProperty {
    var storage: Value
    var key: String?
    public init(wrappedValue: Value) { storage = wrappedValue }
    public var wrappedValue: Value {
        get {
            if let key, let session = ActiveRender.session, let stored = session.boxes[key] as? Value {
                storage = stored
                return stored
            }
            return storage
        }
        set {
            storage = newValue
            if let key, let session = ActiveRender.session {
                session.boxes[key] = newValue
            }
        }
    }
    public var projectedValue: Binding<Value> {
        Binding(get: { self.wrappedValue }, set: { self.wrappedValue = $0 })
    }
    public func bind(_ ctx: RenderContext, label: String) {
        key = ctx.path + "." + label
        if let codec = StateCodecs.make(&storage), let key {
            ctx.session.codecs[key] = codec
            if let pending = ctx.session.pendingRestore.removeValue(forKey: key),
               let decoded = codec.decode(pending) as? Value {
                storage = decoded
                ctx.session.boxes[key] = decoded
                return
            }
        }
        if sessionValue(ctx) == nil {
            ctx.session.boxes[key!] = storage
        } else if let stored = sessionValue(ctx) {
            storage = stored
        }
    }
    func sessionValue(_ ctx: RenderContext) -> Value? {
        guard let key else { return nil }
        return ctx.session.boxes[key] as? Value
    }
}

@propertyWrapper
public struct Binding<Value> {
    var get: () -> Value
    var set: (Value) -> Void
    public init(get: @escaping () -> Value, set: @escaping (Value) -> Void) {
        self.get = get
        self.set = set
    }
    public init(projectedValue: Binding<Value>) { self = projectedValue }
    public var wrappedValue: Value {
        get { get() }
        nonmutating set { set(newValue) }
    }
    public var projectedValue: Binding<Value> { self }
    public static func constant(_ value: Value) -> Binding<Value> {
        Binding(get: { value }, set: { _ in })
    }
}

@propertyWrapper
@dynamicMemberLookup
public struct Bindable<Value> {
    public var wrappedValue: Value
    public init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
    public init(_ wrappedValue: Value) { self.wrappedValue = wrappedValue }
    public var projectedValue: Bindable<Value> { self }
    public subscript<T>(dynamicMember keyPath: ReferenceWritableKeyPath<Value, T>) -> Binding<T> where Value: AnyObject {
        let object = wrappedValue
        return Binding(get: { object[keyPath: keyPath] }, set: { object[keyPath: keyPath] = $0 })
    }
}

@propertyWrapper
public final class Environment<Value>: DynamicProperty {
    enum Source {
        case keyPath(KeyPath<EnvironmentValues, Value>)
        case object
    }
    var source: Source
    var resolved: Value?
    public init(_ keyPath: KeyPath<EnvironmentValues, Value>) { source = .keyPath(keyPath) }
    public init(_ type: Value.Type) where Value: AnyObject { source = .object }
    public var wrappedValue: Value {
        if let resolved { return resolved }
        fatalError("Environment value was read before the preview bound it")
    }
    public func bind(_ ctx: RenderContext, label: String) {
        switch source {
        case .keyPath(let keyPath):
            resolved = ctx.env[keyPath: keyPath]
        case .object:
            let id = ObjectIdentifier(Value.self)
            resolved = ctx.env.objects[id] as? Value
        }
    }
}

public final class PreviewSession {
    public var boxes: [String: Any] = [:]
    var codecs: [String: StateCodec] = [:]
    var pendingRestore: [String: Persisted] = [:]
    var actions: [String: () -> Void] = [:]
    var textSetters: [String: (String) -> Void] = [:]
    var boolSetters: [String: (Bool) -> Void] = [:]
    var selectSetters: [String: (AnyHashable) -> Void] = [:]
    var doubleSetters: [String: (Double) -> Void] = [:]
    var destinations: [String: (Any, RenderContext) -> SceneNode] = [:]
    var observed: Set<ObjectIdentifier> = []
    var nav: [String: [NavItem]] = [:]
    var navTitle: [String: String] = [:]
    var navPopExtra: [String: () -> Void] = [:]
    var cover: [String: (RenderContext) -> SceneNode] = [:]
    var once: Set<String> = Set<String>()
    var previous: [String: Any] = [:]
    var optionBuffer: [PickerOption] = []
    var collectingOptions = false
    var factory: () -> any View
    public var config: PreviewConfig
    public var env: EnvironmentValues
    public private(set) var lastNode = SceneNode(id: "root", kind: "empty")
    public private(set) var lastJSON = ""
    public init(anyView factory: @escaping () -> any View, config: PreviewConfig = PreviewConfig()) {
        self.factory = factory
        self.config = config
        var env = EnvironmentValues()
        env.colorScheme = config.scheme
        env.dynamicTypeSize = DynamicTypeSize.named(config.dynamicType)
        self.env = env
    }
    public convenience init<V: View>(factory: @escaping () -> V, config: PreviewConfig = PreviewConfig()) {
        self.init(anyView: factory, config: config)
    }
    public func renderTree() -> SceneNode {
        actions.removeAll()
        textSetters.removeAll()
        boolSetters.removeAll()
        selectSetters.removeAll()
        doubleSetters.removeAll()
        ActiveRender.session = self
        let root = factory()
        let ctx = RenderContext(path: "root", env: env, session: self, navID: nil)
        let node = withObservationTracking {
            root.renderTree(ctx)
        } onChange: {
            ActiveRender.observationChanges += 1
        }
        lastNode = node
        lastJSON = encodeScene(node)
        return node
    }
    @discardableResult
    public func renderJSON() -> String {
        _ = renderTree()
        return lastJSON
    }
    @discardableResult
    public func send(type: String, id: String = "", text: String? = nil, value: Bool? = nil, tag: String? = nil) -> String {
        ActiveRender.session = self
        switch type {
        case "tap":
            actions[id]?()
        case "setText":
            if let text { textSetters[id]?(text) }
        case "submit":
            actions[id]?()
        case "setBool":
            if let value { boolSetters[id]?(value) }
        case "select":
            if let tag { selectSetters[id]?(AnyHashable(tag)) }
        case "setValue":
            if let text, let number = Double(text) { doubleSetters[id]?(number) }
        case "navPop":
            if var stack = nav[id], !stack.isEmpty {
                stack.removeLast()
                nav[id] = stack
            } else {
                navPopExtra[id]?()
            }
        case "dismissSheet":
            actions[id]?()
        case "env":
            if let text { config.colorScheme = text }
            env.colorScheme = config.scheme
            if let tag { env.dynamicTypeSize = DynamicTypeSize.named(tag) }
        default:
            break
        }
        return renderJSON()
    }
    public func handleJSON(_ json: String) -> String {
        guard let data = json.data(using: .utf8),
              let event = try? JSONDecoder().decode(PreviewEvent.self, from: data) else {
            return renderJSON()
        }
        if event.type == "env" {
            if let scheme = event.colorScheme { config.colorScheme = scheme }
            env.colorScheme = config.scheme
            if let size = event.dynamicType { env.dynamicTypeSize = DynamicTypeSize.named(size) }
            return renderJSON()
        }
        if event.type == "select" {
            ActiveRender.session = self
            if let tag = event.tag { selectSetters[event.id ?? ""]?(AnyHashable(tag)) }
            return renderJSON()
        }
        if event.type == "setValue" {
            ActiveRender.session = self
            if let text = event.text, let number = Double(text) {
                doubleSetters[event.id ?? ""]?(number)
            } else if let number = event.number {
                doubleSetters[event.id ?? ""]?(number)
            }
            return renderJSON()
        }
        return send(type: event.type, id: event.id ?? "", text: event.text, value: event.value, tag: event.tag)
    }
    public func ids(kind: String) -> [String] {
        var found: [String] = []
        func walk(_ node: SceneNode) {
            if node.kind == kind { found.append(node.id) }
            node.children.forEach(walk)
        }
        walk(lastNode)
        return found
    }
    func markOnce(_ id: String) -> Bool { once.insert(id).inserted }
}

struct PreviewEvent: Decodable {
    var type: String
    var id: String?
    var text: String?
    var value: Bool?
    var tag: String?
    var colorScheme: String?
    var dynamicType: String?
    var number: Double?
}

public enum PreviewCatalog {
    static var factories: [String: () -> any View] = [:]
    public static var preferred: String?
    public static func register(name: String, id: String, factory: @escaping () -> any View) {
        factories[id] = factory
        _ = name
    }
    public static func prefer(_ id: String) { preferred = id }
    public static func resolve(config: PreviewConfig) -> () -> any View {
        if let name = config.preview, factories[name] != nil { return factories[name]! }
        if let preferred, factories[preferred] != nil { return factories[preferred]! }
        if factories["ContentView"] != nil { return factories["ContentView"]! }
        return factories.values.first ?? { EmptyView() }
    }
}

@resultBuilder
public struct ViewBuilder {
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<C0: View>(_ c0: C0) -> C0 { c0 }
    public static func buildBlock<C0: View, C1: View>(_ c0: C0, _ c1: C1) -> TupleView<(C0, C1)> { TupleView((c0, c1)) }
    public static func buildBlock<C0: View, C1: View, C2: View>(_ c0: C0, _ c1: C1, _ c2: C2) -> TupleView<(C0, C1, C2)> { TupleView((c0, c1, c2)) }
    public static func buildBlock<C0: View, C1: View, C2: View, C3: View>(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3) -> TupleView<(C0, C1, C2, C3)> { TupleView((c0, c1, c2, c3)) }
    public static func buildBlock<C0: View, C1: View, C2: View, C3: View, C4: View>(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4) -> TupleView<(C0, C1, C2, C3, C4)> { TupleView((c0, c1, c2, c3, c4)) }
    public static func buildBlock<C0: View, C1: View, C2: View, C3: View, C4: View, C5: View>(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5) -> TupleView<(C0, C1, C2, C3, C4, C5)> { TupleView((c0, c1, c2, c3, c4, c5)) }
    public static func buildBlock<C0: View, C1: View, C2: View, C3: View, C4: View, C5: View, C6: View>(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6) -> TupleView<(C0, C1, C2, C3, C4, C5, C6)> { TupleView((c0, c1, c2, c3, c4, c5, c6)) }
    public static func buildBlock<C0: View, C1: View, C2: View, C3: View, C4: View, C5: View, C6: View, C7: View>(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7) -> TupleView<(C0, C1, C2, C3, C4, C5, C6, C7)> { TupleView((c0, c1, c2, c3, c4, c5, c6, c7)) }
    public static func buildBlock<C0: View, C1: View, C2: View, C3: View, C4: View, C5: View, C6: View, C7: View, C8: View>(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8) -> TupleView<(C0, C1, C2, C3, C4, C5, C6, C7, C8)> { TupleView((c0, c1, c2, c3, c4, c5, c6, c7, c8)) }
    public static func buildBlock<C0: View, C1: View, C2: View, C3: View, C4: View, C5: View, C6: View, C7: View, C8: View, C9: View>(_ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4, _ c5: C5, _ c6: C6, _ c7: C7, _ c8: C8, _ c9: C9) -> TupleView<(C0, C1, C2, C3, C4, C5, C6, C7, C8, C9)> { TupleView((c0, c1, c2, c3, c4, c5, c6, c7, c8, c9)) }
    public static func buildOptional<C: View>(_ component: C?) -> OptionalView<C> { OptionalView(component) }
    public static func buildEither<A: View, B: View>(first: A) -> EitherView<A, B> { .first(first) }
    public static func buildEither<A: View, B: View>(second: B) -> EitherView<A, B> { .second(second) }
    public static func buildLimitedAvailability<C: View>(_ component: C) -> C { component }
    public static func buildExpression<C: View>(_ expression: C) -> C { expression }
    public static func buildArray<C: View>(_ components: [C]) -> ArrayView<C> { ArrayView(components) }
}

public protocol View {
    associatedtype Body: View
    @ViewBuilder var body: Body { get }
    func renderTree(_ ctx: RenderContext) -> SceneNode
}

extension View {
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        bindDynamic(ctx)
        if Body.self == Never.self {
            var props = SceneProps()
            props.typeName = String(describing: Self.self)
            props.view = props.typeName
            return SceneNode(id: ctx.path, kind: "unsupported", props: props)
        }
        return body.renderTree(ctx.child(String(describing: Self.self)))
    }
    func bindDynamic(_ ctx: RenderContext) {
        let mirror = Mirror(reflecting: self)
        for child in mirror.children {
            guard let label = child.label else { continue }
            (child.value as? any DynamicProperty)?.bind(ctx, label: label)
        }
    }
}

extension Never: View {
    public var body: Never { fatalError("Never has no body") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        SceneNode(id: ctx.path, kind: "empty")
    }
}

public struct EmptyView: View {
    public init() {}
    public var body: Never { fatalError("EmptyView") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode { SceneNode(id: ctx.path, kind: "empty") }
}

public struct TupleView<T>: View {
    public var value: T
    public init(_ value: T) { self.value = value }
    public var body: Never { fatalError("TupleView") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var children: [SceneNode] = []
        var index = 0
        for child in Mirror(reflecting: value).children {
            if let view = child.value as? any View {
                children.append(view.renderTree(ctx.child(index)))
            }
            index += 1
        }
        return SceneNode(id: ctx.path, kind: "group", children: children)
    }
}

public struct OptionalView<V: View>: View {
    var value: V?
    public init(_ value: V?) { self.value = value }
    public var body: Never { fatalError("OptionalView") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        if let value { return value.renderTree(ctx) }
        return SceneNode(id: ctx.path, kind: "empty")
    }
}

public enum EitherView<A: View, B: View>: View {
    case first(A)
    case second(B)
    public var body: Never { fatalError("EitherView") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        switch self {
        case .first(let view): return view.renderTree(ctx)
        case .second(let view): return view.renderTree(ctx)
        }
    }
}

public struct ArrayView<V: View>: View {
    var views: [V]
    public init(_ views: [V]) { self.views = views }
    public var body: Never { fatalError("ArrayView") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        SceneNode(id: ctx.path, kind: "foreach", children: views.enumerated().map { index, view in
            view.renderTree(ctx.child(index))
        })
    }
}

@freestanding(declaration, names: named(__swiftuiPreviewRegistration))
public macro Preview<Content: View>(@ViewBuilder body: () -> Content) = #externalMacro(module: "SwiftUIMacros", type: "PreviewMacro")

@freestanding(declaration, names: named(__swiftuiPreviewRegistration))
public macro Preview<Content: View>(_ name: String, @ViewBuilder body: () -> Content) = #externalMacro(module: "SwiftUIMacros", type: "PreviewMacro")

struct Tweaked<Content: View>: View {
    var content: Content
    var tweak: (inout RenderContext) -> Void
    var finish: (inout SceneNode, RenderContext) -> Void
    var body: Never { fatalError("Tweaked") }
    func renderTree(_ ctx: RenderContext) -> SceneNode {
        var child = ctx
        tweak(&child)
        var node = content.renderTree(child)
        finish(&node, child)
        return node
    }
}
