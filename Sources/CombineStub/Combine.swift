import Foundation

public protocol Cancellable {
    func cancel()
}

public final class AnyCancellable: Cancellable, Hashable {
    private var handler: (() -> Void)?
    public init(_ cancel: @escaping () -> Void) {
        handler = cancel
    }
    public init<C: Cancellable>(_ canceller: C) {
        handler = { canceller.cancel() }
    }
    public func cancel() {
        handler?()
        handler = nil
    }
    public static func == (lhs: AnyCancellable, rhs: AnyCancellable) -> Bool {
        lhs === rhs
    }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
    public func store(in set: inout Set<AnyCancellable>) {
        set.insert(self)
    }
}

public protocol Publisher {
    associatedtype Output
    associatedtype Failure: Error
    func receive<S: Subscriber>(_ subscriber: S) where S.Input == Output, S.Failure == Failure
}

public protocol Subscriber {
    associatedtype Input
    associatedtype Failure: Error
    func receive(_ input: Input)
}

public protocol Subject: Publisher {
    func send(_ value: Output)
}

public final class PassthroughSubject<Output, Failure: Error>: Subject, Cancellable {
    public typealias Output = Output
    public typealias Failure = Failure
    var listeners: [(Output) -> Void] = []
    public init() {}
    public func send(_ value: Output) {
        for listener in listeners { listener(value) }
    }
    public func receive<S: Subscriber>(_ subscriber: S) where S.Input == Output, S.Failure == Failure {
        listeners.append { subscriber.receive($0) }
    }
    public func sink(receiveValue: @escaping (Output) -> Void) -> AnyCancellable {
        listeners.append(receiveValue)
        let index = listeners.count - 1
        return AnyCancellable { [weak self] in
            guard let self, index < self.listeners.count else { return }
            self.listeners[index] = { _ in }
        }
    }
    public func cancel() {
        listeners.removeAll()
    }
}

public final class CurrentValueSubject<Output, Failure: Error>: Subject, Cancellable {
    public typealias Output = Output
    public typealias Failure = Failure
    public private(set) var value: Output
    var listeners: [(Output) -> Void] = []
    public init(_ value: Output) {
        self.value = value
    }
    public func send(_ value: Output) {
        self.value = value
        for listener in listeners { listener(value) }
    }
    public func receive<S: Subscriber>(_ subscriber: S) where S.Input == Output, S.Failure == Failure {
        subscriber.receive(value)
        listeners.append { subscriber.receive($0) }
    }
    public func sink(receiveValue: @escaping (Output) -> Void) -> AnyCancellable {
        receiveValue(value)
        listeners.append(receiveValue)
        let index = listeners.count - 1
        return AnyCancellable { [weak self] in
            guard let self, index < self.listeners.count else { return }
            self.listeners[index] = { _ in }
        }
    }
    public func cancel() {
        listeners.removeAll()
    }
}

public final class ObservableObjectPublisher: Cancellable {
    var listeners: [() -> Void] = []
    public init() {}
    public func send() {
        for listener in listeners { listener() }
    }
    public func sink(_ receiveValue: @escaping () -> Void) -> AnyCancellable {
        listeners.append(receiveValue)
        let index = listeners.count - 1
        return AnyCancellable { [weak self] in
            guard let self, index < self.listeners.count else { return }
            self.listeners[index] = {}
        }
    }
    public func cancel() {
        listeners.removeAll()
    }
}

enum PublisherStore {
    static var boxes: [ObjectIdentifier: ObservableObjectPublisher] = [:]
}

public protocol ObservableObject: AnyObject {
    var objectWillChange: ObservableObjectPublisher { get }
}

extension ObservableObject {
    public var objectWillChange: ObservableObjectPublisher {
        let id = ObjectIdentifier(self)
        if let existing = PublisherStore.boxes[id] { return existing }
        let created = ObservableObjectPublisher()
        PublisherStore.boxes[id] = created
        return created
    }
}

@propertyWrapper
public struct Published<Value> {
    var value: Value
    public init(wrappedValue: Value) {
        value = wrappedValue
    }
    public var wrappedValue: Value {
        get { value }
        set { value = newValue }
    }
    public static subscript<EnclosingSelf: ObservableObject>(
        _enclosingInstance object: EnclosingSelf,
        wrapped wrappedKeyPath: ReferenceWritableKeyPath<EnclosingSelf, Value>,
        storage storageKeyPath: ReferenceWritableKeyPath<EnclosingSelf, Self>
    ) -> Value {
        get { object[keyPath: storageKeyPath].value }
        set {
            object.objectWillChange.send()
            object[keyPath: storageKeyPath].value = newValue
        }
    }
    public var projectedValue: Published<Value> { self }
}

public struct Just<Output>: Publisher {
    public typealias Failure = Never
    public var output: Output
    public init(_ output: Output) { self.output = output }
    public func receive<S: Subscriber>(_ subscriber: S) where S.Input == Output, S.Failure == Never {
        subscriber.receive(output)
    }
}
