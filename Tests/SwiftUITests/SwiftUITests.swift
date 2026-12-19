import Combine
import CoreLocation
import SwiftUI
import XCTest

struct CounterView: View {
    @State var n = 0
    var body: some View {
        VStack {
            Text("Count \(n)")
            Button("Inc") { n += 1 }
        }
    }
}

struct FieldView: View {
    @State var text = ""
    var body: some View { TextField("Search", text: $text) }
}

struct SwitchView: View {
    @State var on = false
    var body: some View { Toggle("Alerts", isOn: $on) }
}

struct NavSample: View {
    var body: some View {
        NavigationStack {
            NavigationLink("Go", destination: Text("Arrived").navigationTitle("Detail"))
                .navigationTitle("Home")
        }
    }
}

struct PadSample: View {
    var body: some View {
        VStack { Text("A"); Text("B") }.padding(8)
    }
}

enum PersistFilter: String {
    case all
    case near
}

struct PersistView: View {
    @State var on = false
    @State var count = 2
    @State var amount = 1.5
    @State var name = "ada"
    @State var note: String? = nil
    @State var filter = PersistFilter.all
    var body: some View {
        VStack {
            Text("on=\(on) count=\(count) amount=\(amount) name=\(name) note=\(note ?? "nil") filter=\(filter.rawValue)")
            Button("Flip") {
                on.toggle()
                count += 3
                amount += 0.25
                name = "bea"
                note = "x"
                filter = .near
            }
        }
    }
}

struct InkSample: View {
    var body: some View { Text("Ink").foregroundStyle(.primary) }
}

struct SchemeRead: View {
    @Environment(\.colorScheme) var scheme
    var body: some View { Text(scheme == .dark ? "dark-scheme" : "light-scheme") }
}

@Observable
final class TitleModel {
    var title = "Hello"
}

struct TitleView: View {
    var model: TitleModel
    var body: some View { Text(model.title) }
}

final class SwiftUITests: XCTestCase {
    func testStacksAndPadding() {
        let session = PreviewSession(factory: { PadSample() })
        let json = session.renderJSON()
        XCTAssertTrue(json.contains("\"kind\":\"vstack\""), json)
        XCTAssertTrue(json.contains("\"text\":\"A\""), json)
        XCTAssertTrue(json.contains("\"text\":\"B\""), json)
        XCTAssertTrue(json.contains("\"type\":\"padding\""), json)
        XCTAssertTrue(json.contains("\"amount\":8"), json)
    }

    func testStateTap() {
        let session = PreviewSession(factory: { CounterView() })
        XCTAssertTrue(session.renderJSON().contains("Count 0"))
        let id = session.ids(kind: "button").first
        XCTAssertNotNil(id)
        session.send(type: "tap", id: id ?? "")
        XCTAssertTrue(session.lastJSON.contains("Count 1"), session.lastJSON)
    }

    func testTextFieldAndToggle() {
        let field = PreviewSession(factory: { FieldView() })
        _ = field.renderJSON()
        let fieldID = field.ids(kind: "textfield").first ?? ""
        field.send(type: "setText", id: fieldID, text: "Harbor")
        XCTAssertTrue(field.lastJSON.contains("Harbor"), field.lastJSON)
        let toggle = PreviewSession(factory: { SwitchView() })
        _ = toggle.renderJSON()
        let toggleID = toggle.ids(kind: "toggle").first ?? ""
        toggle.send(type: "setBool", id: toggleID, value: true)
        XCTAssertTrue(toggle.lastJSON.contains("\"isOn\":true"), toggle.lastJSON)
    }

    func testNavigation() {
        let session = PreviewSession(factory: { NavSample() })
        let first = session.renderJSON()
        XCTAssertTrue(first.contains("Home"), first)
        let link = session.ids(kind: "navlink").first ?? ""
        session.send(type: "tap", id: link)
        XCTAssertTrue(session.lastJSON.contains("Detail"), session.lastJSON)
        let nav = session.ids(kind: "navstack").first ?? ""
        session.send(type: "navPop", id: nav)
        XCTAssertTrue(session.lastJSON.contains("Home"), session.lastJSON)
        XCTAssertFalse(session.lastJSON.contains("\"backVisible\":true"))
    }

    func testColorSchemeAndEnvironment() {
        var light = PreviewConfig()
        light.colorScheme = "light"
        var dark = PreviewConfig()
        dark.colorScheme = "dark"
        let lightJSON = PreviewSession(factory: { InkSample() }, config: light).renderJSON()
        let darkJSON = PreviewSession(factory: { InkSample() }, config: dark).renderJSON()
        XCTAssertTrue(lightJSON.contains("\"r\":0"), lightJSON)
        XCTAssertTrue(darkJSON.contains("\"r\":1"), darkJSON)
        XCTAssertNotEqual(lightJSON, darkJSON)
        let scheme = PreviewSession(factory: { SchemeRead() }, config: dark).renderJSON()
        XCTAssertTrue(scheme.contains("dark-scheme"), scheme)
    }

    func testPrimitiveStateRestores() {
        let first = PreviewSession(factory: { PersistView() })
        _ = first.renderJSON()
        let button = first.ids(kind: "button").first ?? ""
        first.send(type: "tap", id: button)
        let snap = first.exportStateJSON()
        XCTAssertTrue(snap.contains("\"type\":\"bool\""), snap)
        XCTAssertTrue(snap.contains("\"type\":\"int\""), snap)
        XCTAssertTrue(snap.contains("\"type\":\"double\""), snap)
        XCTAssertTrue(snap.contains("\"type\":\"string\""), snap)
        XCTAssertTrue(snap.contains("optional-string"), snap)
        XCTAssertTrue(snap.contains("raw-string:PersistFilter"), snap)
        let second = PreviewSession(factory: { PersistView() })
        second.importStateJSON(snap)
        let json = second.renderJSON()
        XCTAssertTrue(json.contains("on=true"), json)
        XCTAssertTrue(json.contains("count=5"), json)
        XCTAssertTrue(json.contains("name=bea"), json)
        XCTAssertTrue(json.contains("note=x"), json)
        XCTAssertTrue(json.contains("filter=near"), json)
        XCTAssertTrue(json.contains("1.75"), json)
    }

    func testObservable() {
        let model = TitleModel()
        let session = PreviewSession(factory: { TitleView(model: model) })
        XCTAssertTrue(session.renderJSON().contains("Hello"))
        let before = ActiveRender.observationChanges
        model.title = "Updated"
        XCTAssertGreaterThan(ActiveRender.observationChanges, before)
        XCTAssertTrue(session.renderJSON().contains("Updated"), session.lastJSON)
    }

    func testExpandedControlsAndLayout() {
        let session = PreviewSession(factory: { GalleryProbe() })
        let json = session.renderJSON()
        XCTAssertTrue(json.contains("\"kind\":\"slider\""), json)
        XCTAssertTrue(json.contains("\"kind\":\"stepper\""), json)
        XCTAssertTrue(json.contains("\"kind\":\"secureField\""), json)
        XCTAssertTrue(json.contains("\"kind\":\"tabView\""), json)
        XCTAssertTrue(json.contains("\"kind\":\"disclosureGroup\""), json)
        XCTAssertTrue(json.contains("teal") || json.contains("0.188"), json)
        let slider = session.ids(kind: "slider").first ?? ""
        session.send(type: "setValue", id: slider, text: "0.8")
        XCTAssertTrue(session.lastJSON.contains("0.8"), session.lastJSON)
        let stepper = session.ids(kind: "stepper").first ?? ""
        session.send(type: "tap", id: stepper)
        XCTAssertTrue(session.lastJSON.contains("\"value\":3") || session.lastJSON.contains("\"value\":3.0"), session.lastJSON)
        let disclosure = session.ids(kind: "disclosureGroup").first ?? ""
        session.send(type: "tap", id: disclosure)
        XCTAssertTrue(session.lastJSON.contains("Details"), session.lastJSON)
    }

    func testCombineAndLocationStubs() {
        let subject = CurrentValueSubject<Int, Never>(2)
        XCTAssertEqual(subject.value, 2)
        subject.send(4)
        XCTAssertEqual(subject.value, 4)
        let manager = CLLocationManager()
        XCTAssertEqual(manager.authorizationStatus, .authorizedWhenInUse)
        XCTAssertEqual(kCLLocationAccuracyBest, -1)
        let app = ProbeApp()
        let session = PreviewSession(anyView: { app.body.rootView() })
        XCTAssertTrue(session.renderJSON().contains("Window"), session.lastJSON)
    }

    func testLabeledPickerInsetAndSemanticOpacity() {
        let labeled = PreviewSession(factory: { LabeledContent("Name", value: "Ada") })
        let labeledJSON = labeled.renderJSON()
        XCTAssertTrue(labeledJSON.contains("Name"), labeledJSON)
        XCTAssertTrue(labeledJSON.contains("Ada"), labeledJSON)
        let picker = PreviewSession(factory: { LabelPicker() })
        let pickerJSON = picker.renderJSON()
        XCTAssertTrue(pickerJSON.contains("Choice"), pickerJSON)
        XCTAssertTrue(pickerJSON.contains("One"), pickerJSON)
        let inset = PreviewSession(factory: { InsetProbe() })
        let insetJSON = inset.renderJSON()
        XCTAssertTrue(insetJSON.contains("Bar"), insetJSON)
        XCTAssertTrue(insetJSON.contains("Side"), insetJSON)
        var light = PreviewConfig()
        light.colorScheme = "light"
        var dark = PreviewConfig()
        dark.colorScheme = "dark"
        let lightJSON = PreviewSession(factory: { FadeProbe() }, config: light).renderJSON()
        let darkJSON = PreviewSession(factory: { FadeProbe() }, config: dark).renderJSON()
        XCTAssertTrue(lightJSON.contains("\"r\":0"), lightJSON)
        XCTAssertTrue(darkJSON.contains("\"r\":1"), darkJSON)
        XCTAssertTrue(lightJSON.contains("0.5"), lightJSON)
        XCTAssertTrue(darkJSON.contains("0.5"), darkJSON)
        XCTAssertNotEqual(lightJSON, darkJSON)
    }

    func testPublishedNotifiesObservedObject() {
        let model = CountBox()
        var sent = 0
        let token = model.objectWillChange.sink { sent += 1 }
        let session = PreviewSession(factory: { CountView(model: model) })
        XCTAssertTrue(session.renderJSON().contains("n=1"))
        let before = ActiveRender.observationChanges
        model.count = 7
        XCTAssertGreaterThan(sent, 0)
        XCTAssertGreaterThan(ActiveRender.observationChanges, before)
        XCTAssertTrue(session.renderJSON().contains("n=7"), session.lastJSON)
        token.cancel()
    }
}

struct GalleryProbe: View {
    @State var amount = 0.4
    @State var steps = 2
    @State var secret = ""
    @State var tab = 0
    @State var expanded = false
    var body: some View {
        VStack {
            SecureField("Secret", text: $secret)
            Slider(value: $amount, in: 0...1)
            Stepper("Steps", value: $steps, in: 0...8)
            TabView(selection: $tab) {
                Text("One").tag(0)
                Text("Two").tag(1)
            }
            DisclosureGroup("More", isExpanded: $expanded) {
                Text("Details")
            }
            Color.teal.frame(height: 8)
        }
    }
}

struct LabelPicker: View {
    @State var choice = "One"
    var body: some View {
        Picker(selection: $choice) {
            Text("One").tag("One")
            Text("Two").tag("Two")
        } label: {
            Text("Choice")
        }
    }
}

struct InsetProbe: View {
    var body: some View {
        Text("Body")
            .safeAreaInset(edge: .bottom) { Text("Bar") }
            .safeAreaInset(edge: .trailing) { Text("Side") }
    }
}

struct FadeProbe: View {
    var body: some View {
        Text("Fade").foregroundStyle(Color.primary.opacity(0.5))
    }
}

final class CountBox: ObservableObject {
    @Published var count = 1
}

struct CountView: View {
    @ObservedObject var model: CountBox
    var body: some View { Text("n=\(model.count)") }
}

struct ProbeApp: App {
    var body: some Scene {
        WindowGroup {
            Text("Window")
        }
    }
}

