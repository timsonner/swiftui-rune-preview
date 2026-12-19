import Foundation

public protocol Scene {
    associatedtype Body: Scene
    @SceneBuilder var body: Body { get }
    func rootView() -> any View
}

public struct EmptyScene: Scene {
    public init() {}
    public var body: EmptyScene { self }
    public func rootView() -> any View { EmptyView() }
}

extension Scene {
    public func rootView() -> any View {
        if Body.self == EmptyScene.self { return EmptyView() }
        return body.rootView()
    }
}

public protocol App {
    associatedtype Body: Scene
    @SceneBuilder var body: Body { get }
    init()
}

extension App {
    public static func main() {}
}

public struct WindowGroup<Content: View>: Scene {
    var content: Content
    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.content = content()
        _ = title
    }
    public var body: EmptyScene { EmptyScene() }
    public func rootView() -> any View { content }
}

@resultBuilder
public struct SceneBuilder {
    public static func buildBlock<S: Scene>(_ scene: S) -> S { scene }
    public static func buildOptional<S: Scene>(_ scene: S?) -> S? { scene }
}

public struct Settings<Content: View>: Scene {
    var content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: EmptyScene { EmptyScene() }
    public func rootView() -> any View { content }
}
