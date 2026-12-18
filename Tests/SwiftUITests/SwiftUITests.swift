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

    func testObservable() {
        let model = TitleModel()
        let session = PreviewSession(factory: { TitleView(model: model) })
        XCTAssertTrue(session.renderJSON().contains("Hello"))
        let before = ActiveRender.observationChanges
        model.title = "Updated"
        XCTAssertGreaterThan(ActiveRender.observationChanges, before)
        XCTAssertTrue(session.renderJSON().contains("Updated"), session.lastJSON)
    }
}
