import Foundation

public struct SecureField<Label: View>: View {
    var title: String
    var text: Binding<String>
    public init(_ title: String, text: Binding<String>) where Label == Text {
        self.title = title
        self.text = text
    }
    public var body: Never { fatalError("SecureField") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let binding = text
        ctx.session.textSetters[ctx.path] = { binding.wrappedValue = $0 }
        var props = SceneProps()
        props.view = "SecureField"
        props.text = binding.wrappedValue
        props.placeholder = title
        props.secure = true
        props.color = (ctx.env.foreground ?? .primary).resolve(ctx.env.colorScheme)
        return SceneNode(id: ctx.path, kind: "secureField", props: props)
    }
}

public struct TextEditor: View {
    var text: Binding<String>
    public init(text: Binding<String>) { self.text = text }
    public var body: Never { fatalError("TextEditor") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let binding = text
        ctx.session.textSetters[ctx.path] = { binding.wrappedValue = $0 }
        var props = SceneProps()
        props.view = "TextEditor"
        props.text = binding.wrappedValue
        props.color = (ctx.env.foreground ?? .primary).resolve(ctx.env.colorScheme)
        return SceneNode(id: ctx.path, kind: "textEditor", props: props)
    }
}

public struct Slider<Label: View, ValueLabel: View>: View {
    var value: Binding<Double>
    var bounds: ClosedRange<Double>
    var step: Double?
    public init(value: Binding<Double>, in bounds: ClosedRange<Double> = 0...1, step: Double? = nil) where Label == EmptyView, ValueLabel == EmptyView {
        self.value = value
        self.bounds = bounds
        self.step = step
    }
    public var body: Never { fatalError("Slider") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let binding = value
        ctx.session.doubleSetters[ctx.path] = { next in
            var clamped = min(max(next, bounds.lowerBound), bounds.upperBound)
            if let step, step > 0 {
                clamped = (clamped / step).rounded() * step
            }
            binding.wrappedValue = clamped
        }
        ctx.session.actions[ctx.path] = {
            let span = bounds.upperBound - bounds.lowerBound
            let next = binding.wrappedValue + (step ?? span / 10)
            binding.wrappedValue = next > bounds.upperBound ? bounds.lowerBound : next
        }
        var props = SceneProps()
        props.view = "Slider"
        props.value = binding.wrappedValue
        props.minValue = bounds.lowerBound
        props.maxValue = bounds.upperBound
        props.step = step
        props.tint = (ctx.env.tint ?? .systemBlue).resolve(ctx.env.colorScheme)
        props.action = "tap"
        return SceneNode(id: ctx.path, kind: "slider", props: props)
    }
}

public struct Stepper<Label: View>: View {
    var title: String
    var value: Binding<Double>
    var bounds: ClosedRange<Double>
    var step: Double
    var label: Label?
    public init(_ title: String, value: Binding<Int>, in bounds: ClosedRange<Int> = Int.min...Int.max, step: Int = 1) where Label == Text {
        self.title = title
        self.value = Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Int($0) })
        self.bounds = Double(bounds.lowerBound)...Double(bounds.upperBound)
        self.step = Double(step)
        self.label = nil
    }
    public init(_ title: String, value: Binding<Double>, in bounds: ClosedRange<Double> = -Double.greatestFiniteMagnitude...Double.greatestFiniteMagnitude, step: Double = 1) where Label == Text {
        self.title = title
        self.value = value
        self.bounds = bounds
        self.step = step
        self.label = nil
    }
    public init(value: Binding<Int>, in bounds: ClosedRange<Int> = Int.min...Int.max, step: Int = 1, @ViewBuilder label: () -> Label) {
        self.title = ""
        self.value = Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = Int($0) })
        self.bounds = Double(bounds.lowerBound)...Double(bounds.upperBound)
        self.step = Double(step)
        self.label = label()
    }
    public var body: Never { fatalError("Stepper") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let binding = value
        ctx.session.actions[ctx.path] = {
            binding.wrappedValue = min(binding.wrappedValue + step, bounds.upperBound)
        }
        ctx.session.doubleSetters[ctx.path] = { next in
            binding.wrappedValue = min(max(next, bounds.lowerBound), bounds.upperBound)
        }
        var props = SceneProps()
        props.view = "Stepper"
        props.title = title
        props.value = binding.wrappedValue
        props.minValue = bounds.lowerBound
        props.maxValue = bounds.upperBound
        props.step = step
        props.action = "tap"
        var children: [SceneNode] = []
        if let label { children = [label.renderTree(ctx.child(0))] }
        return SceneNode(id: ctx.path, kind: "stepper", props: props, children: children)
    }
}

public struct Gauge<Label: View, CurrentValueLabel: View, BoundsLabel: View, MarkedValueLabels: View>: View {
    var title: String
    var value: Double
    var bounds: ClosedRange<Double>
    public init(value: Double, in bounds: ClosedRange<Double> = 0...1) where Label == EmptyView, CurrentValueLabel == EmptyView, BoundsLabel == EmptyView, MarkedValueLabels == EmptyView {
        self.title = ""
        self.value = value
        self.bounds = bounds
    }
    public init(value: Double, in bounds: ClosedRange<Double> = 0...1, @ViewBuilder label: () -> Label) where CurrentValueLabel == EmptyView, BoundsLabel == EmptyView, MarkedValueLabels == EmptyView {
        self.title = ""
        self.value = value
        self.bounds = bounds
        _ = label
    }
    public init(_ title: String, value: Double, in bounds: ClosedRange<Double> = 0...1) where Label == Text, CurrentValueLabel == EmptyView, BoundsLabel == EmptyView, MarkedValueLabels == EmptyView {
        self.title = title
        self.value = value
        self.bounds = bounds
    }
    public var body: Never { fatalError("Gauge") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "Gauge"
        props.title = title
        props.value = value
        props.minValue = bounds.lowerBound
        props.maxValue = bounds.upperBound
        props.tint = (ctx.env.tint ?? .systemBlue).resolve(ctx.env.colorScheme)
        return SceneNode(id: ctx.path, kind: "gauge", props: props)
    }
}

public struct DatePicker<Label: View>: View {
    var title: String
    var selection: Binding<Date>
    public init(_ title: String, selection: Binding<Date>, displayedComponents: DatePickerComponents = [.hourAndMinute, .date]) where Label == Text {
        self.title = title
        self.selection = selection
        _ = displayedComponents
    }
    public var body: Never { fatalError("DatePicker") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "DatePicker"
        props.title = title
        props.text = ISO8601DateFormatter().string(from: selection.wrappedValue)
        props.color = (ctx.env.foreground ?? .primary).resolve(ctx.env.colorScheme)
        return SceneNode(id: ctx.path, kind: "datePicker", props: props)
    }
}

public struct DatePickerComponents: OptionSet {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let hourAndMinute = DatePickerComponents(rawValue: 1)
    public static let date = DatePickerComponents(rawValue: 2)
}

public struct ColorPicker<Label: View>: View {
    var title: String
    var selection: Binding<Color>
    public init(_ title: String, selection: Binding<Color>, supportsOpacity: Bool = true) where Label == Text {
        self.title = title
        self.selection = selection
        _ = supportsOpacity
    }
    public var body: Never { fatalError("ColorPicker") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "ColorPicker"
        props.title = title
        props.fill = selection.wrappedValue.resolve(ctx.env.colorScheme)
        props.color = (ctx.env.foreground ?? .primary).resolve(ctx.env.colorScheme)
        return SceneNode(id: ctx.path, kind: "colorPicker", props: props)
    }
}

public struct Menu<Label: View, Content: View>: View {
    var label: Label
    var content: Content
    public init(_ title: String, @ViewBuilder content: () -> Content) where Label == Text {
        self.label = Text(title)
        self.content = content()
    }
    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        self.label = label()
    }
    public var body: Never { fatalError("Menu") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let items = flattenNodes(content.renderTree(ctx.child("content")))
        var props = SceneProps()
        props.view = "Menu"
        props.action = "tap"
        props.buttonStyle = "bordered"
        props.tint = (ctx.env.tint ?? .systemBlue).resolve(ctx.env.colorScheme)
        var children = [label.renderTree(ctx.child("label"))]
        children.append(contentsOf: items)
        return SceneNode(id: ctx.path, kind: "menu", props: props, children: children)
    }
}

public struct Link<Label: View>: View {
    var destination: URL
    var label: Label
    public init(_ title: String, destination: URL) where Label == Text {
        self.destination = destination
        self.label = Text(title)
    }
    public init(destination: URL, @ViewBuilder label: () -> Label) {
        self.destination = destination
        self.label = label()
    }
    public var body: Never { fatalError("Link") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "Link"
        props.url = destination.absoluteString
        props.tint = (ctx.env.tint ?? .systemBlue).resolve(ctx.env.colorScheme)
        props.color = props.tint
        return SceneNode(id: ctx.path, kind: "link", props: props, children: [label.renderTree(ctx.child(0))])
    }
}

public struct ShareLink<Label: View>: View {
    var item: String
    var label: Label?
    var title: String
    public init(item: String) where Label == EmptyView {
        self.item = item
        self.label = nil
        self.title = "Share"
    }
    public init(_ title: String, item: String) where Label == Text {
        self.item = item
        self.label = Text(title)
        self.title = title
    }
    public init(item: String, @ViewBuilder label: () -> Label) {
        self.item = item
        self.label = label()
        self.title = ""
    }
    public var body: Never { fatalError("ShareLink") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "ShareLink"
        props.title = title.isEmpty ? "Share" : title
        props.text = item
        props.buttonStyle = "bordered"
        props.tint = (ctx.env.tint ?? .systemBlue).resolve(ctx.env.colorScheme)
        var children: [SceneNode] = []
        if let label {
            children = [label.renderTree(ctx.child(0))]
        } else {
            children = [Text("Share").renderTree(ctx.child(0))]
        }
        return SceneNode(id: ctx.path, kind: "button", props: props, children: children)
    }
}

public struct PasteButton: View {
    var onPaste: ([String]) -> Void
    public init(payloadType: String.Type = String.self, onPaste: @escaping ([String]) -> Void) {
        _ = payloadType
        self.onPaste = onPaste
    }
    public var body: Never { fatalError("PasteButton") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let paste = onPaste
        ctx.session.actions[ctx.path] = { paste(["preview"]) }
        var props = SceneProps()
        props.view = "PasteButton"
        props.action = "tap"
        props.buttonStyle = "bordered"
        return SceneNode(id: ctx.path, kind: "button", props: props, children: [Text("Paste").renderTree(ctx.child(0))])
    }
}

public struct EditButton: View {
    public init() {}
    public var body: Never { fatalError("EditButton") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "EditButton"
        props.action = "tap"
        return SceneNode(id: ctx.path, kind: "button", props: props, children: [Text("Edit").renderTree(ctx.child(0))])
    }
}

public struct RenameButton: View {
    public init() {}
    public var body: Never { fatalError("RenameButton") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "RenameButton"
        props.action = "tap"
        return SceneNode(id: ctx.path, kind: "button", props: props, children: [Text("Rename").renderTree(ctx.child(0))])
    }
}
