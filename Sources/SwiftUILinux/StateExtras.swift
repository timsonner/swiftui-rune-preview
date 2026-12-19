import Combine
import Foundation

@propertyWrapper
public final class StateObject<ObjectType: ObservableObject>: DynamicProperty {
    var thunk: () -> ObjectType
    var storage: ObjectType?
    var key: String?
    public init(wrappedValue thunk: @autoclosure @escaping () -> ObjectType) {
        self.thunk = thunk
    }
    public var wrappedValue: ObjectType {
        if let storage { return storage }
        let created = thunk()
        storage = created
        return created
    }
    public var projectedValue: ObservedObject<ObjectType>.Wrapper {
        ObservedObject(wrappedValue: wrappedValue).projectedValue
    }
    public func bind(_ ctx: RenderContext, label: String) {
        key = ctx.path + "." + label
        if let key, let stored = ctx.session.boxes[key] as? ObjectType {
            storage = stored
        } else if storage == nil {
            let created = thunk()
            storage = created
            if let key { ctx.session.boxes[key] = created }
        } else if let key, let storage {
            ctx.session.boxes[key] = storage
        }
        if let storage { watchObject(storage, session: ctx.session) }
    }
}

@propertyWrapper
@dynamicMemberLookup
public final class ObservedObject<ObjectType: ObservableObject>: DynamicProperty {
    public var wrappedValue: ObjectType
    public init(wrappedValue: ObjectType) { self.wrappedValue = wrappedValue }
    public init(initialValue: ObjectType) { self.wrappedValue = initialValue }
    public var projectedValue: Wrapper { Wrapper(object: wrappedValue) }
    public func bind(_ ctx: RenderContext, label: String) {
        _ = label
        watchObject(wrappedValue, session: ctx.session)
    }
    public subscript<Subject>(dynamicMember keyPath: ReferenceWritableKeyPath<ObjectType, Subject>) -> Binding<Subject> {
        let object = wrappedValue
        return Binding(get: { object[keyPath: keyPath] }, set: { object[keyPath: keyPath] = $0 })
    }
    @dynamicMemberLookup
    public struct Wrapper {
        var object: ObjectType
        public subscript<Subject>(dynamicMember keyPath: ReferenceWritableKeyPath<ObjectType, Subject>) -> Binding<Subject> {
            Binding(get: { object[keyPath: keyPath] }, set: { object[keyPath: keyPath] = $0 })
        }
    }
}

@propertyWrapper
public final class EnvironmentObject<ObjectType: ObservableObject>: DynamicProperty {
    var resolved: ObjectType?
    public init() {}
    public var wrappedValue: ObjectType {
        if let resolved { return resolved }
        fatalError("EnvironmentObject was read before the preview bound it")
    }
    public func bind(_ ctx: RenderContext, label: String) {
        _ = label
        resolved = ctx.env.objects[ObjectIdentifier(ObjectType.self)] as? ObjectType
        if let resolved { watchObject(resolved, session: ctx.session) }
    }
}

func watchObject(_ object: some ObservableObject, session: PreviewSession) {
    let id = ObjectIdentifier(object)
    if session.observed.insert(id).inserted {
        _ = object.objectWillChange.sink {
            ActiveRender.observationChanges += 1
        }
    }
}

enum StorageBox {
    static var app: [String: Any] = [:]
    static var scene: [String: Any] = [:]
}

@propertyWrapper
public final class AppStorage<Value>: DynamicProperty {
    var key: String
    var defaultValue: Value
    public init(wrappedValue: Value, _ key: String) {
        self.key = key
        self.defaultValue = wrappedValue
    }
    public var wrappedValue: Value {
        get { StorageBox.app[key] as? Value ?? defaultValue }
        set { StorageBox.app[key] = newValue }
    }
    public var projectedValue: Binding<Value> {
        Binding(get: { self.wrappedValue }, set: { self.wrappedValue = $0 })
    }
    public func bind(_ ctx: RenderContext, label: String) {
        _ = ctx
        _ = label
        if StorageBox.app[key] == nil { StorageBox.app[key] = defaultValue }
    }
}

@propertyWrapper
public final class SceneStorage<Value>: DynamicProperty {
    var key: String
    var defaultValue: Value
    public init(wrappedValue: Value, _ key: String) {
        self.key = key
        self.defaultValue = wrappedValue
    }
    public var wrappedValue: Value {
        get { StorageBox.scene[key] as? Value ?? defaultValue }
        set { StorageBox.scene[key] = newValue }
    }
    public var projectedValue: Binding<Value> {
        Binding(get: { self.wrappedValue }, set: { self.wrappedValue = $0 })
    }
    public func bind(_ ctx: RenderContext, label: String) {
        _ = ctx
        _ = label
        if StorageBox.scene[key] == nil { StorageBox.scene[key] = defaultValue }
    }
}

@propertyWrapper
public final class FocusState<Value: Hashable>: DynamicProperty {
    var storage: Value
    var key: String?
    public init() where Value == Bool { storage = false }
    public init<T>() where Value == T? { storage = Optional<T>.none }
    public var wrappedValue: Value {
        get {
            if let key, let session = ActiveRender.session, let stored = session.boxes[key] as? Value {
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
        if let key, ctx.session.boxes[key] == nil {
            ctx.session.boxes[key] = storage
        }
    }
}

@propertyWrapper
public final class Namespace: DynamicProperty {
    public struct ID: Hashable {
        public init() {}
    }
    public var wrappedValue: ID
    public init() { wrappedValue = ID() }
    public func bind(_ ctx: RenderContext, label: String) {
        _ = ctx
        _ = label
    }
}

public protocol EnvironmentKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

@attached(accessor, names: named(get), named(set))
@attached(peer, names: prefixed(__Key_))
public macro Entry() = #externalMacro(module: "SwiftUIMacros", type: "EntryMacro")
