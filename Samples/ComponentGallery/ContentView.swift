import Combine
import CoreLocation
import Observation
import SwiftUI

@Observable
final class GalleryModel {
    var title = "Gallery"
}

final class CountModel: ObservableObject {
    @Published var count = 1
}

struct GalleryItem: Identifiable {
    var id: String
    var name: String
}

struct ContentView: View {
    @State var query = ""
    @State var secret = ""
    @State var notes = "Notes"
    @State var alerts = true
    @State var amount = 0.4
    @State var steps = 2
    @State var choice = "One"
    @State var tab = "controls"
    @State var expanded = true
    @State var showAlert = false
    @State var showDialog = false
    @State var showSheet = false
    @State var color = Color.teal
    @State var date = Date()
    @StateObject var counter = CountModel()
    @AppStorage("gallery.flag") var stored = false
    var model = GalleryModel()
    var items = [
        GalleryItem(id: "a", name: "Harbor"),
        GalleryItem(id: "b", name: "Ridge"),
    ]
    var body: some View {
        NavigationStack {
            TabView(selection: $tab) {
                Tab("Controls", systemImage: "star", value: "controls") {
                    controls
                }
                Tab("Layout", systemImage: "square.grid.2x2", value: "layout") {
                    layout
                }
                Tab("Chrome", systemImage: "gearshape", value: "chrome") {
                    chrome
                }
            }
            .navigationTitle(model.title)
        }
    }
    var controls: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Group {
                    Text("Controls")
                        .font(.title2)
                        .bold()
                    SecureField("Secret", text: $secret)
                    TextEditor(text: $notes)
                        .frame(height: 72)
                    Slider(value: $amount, in: 0...1)
                    Stepper("Steps \(steps)", value: $steps, in: 0...8)
                    Gauge("Level", value: amount)
                    DatePicker("When", selection: $date)
                    ColorPicker("Tint", selection: $color)
                    Toggle("Alerts", isOn: $alerts)
                        .toggleStyle(.switch)
                }
                Group {
                    Picker("Choice", selection: $choice) {
                        Text("One").tag("One")
                        Text("Two").tag("Two")
                    }
                    .pickerStyle(.segmented)
                    Menu("Menu") {
                        Button("First") {}
                        Button("Second") {}
                    }
                    Link("Docs", destination: URL(string: "https://example.com")!)
                    ShareLink(item: "Gallery")
                    PasteButton { _ in }
                    HStack {
                        EditButton()
                        RenameButton()
                    }
                    Button("Show Alert") { showAlert = true }
                        .buttonStyle(.borderedProminent)
                    Button("Delete", role: .destructive) {}
                }
                Group {
                    ProgressView(value: amount)
                    Text("Count \(counter.count)")
                    Button("Inc") { counter.count += 1 }
                    Toggle("Stored", isOn: $stored)
                }
            }
            .padding()
        }
        .tabItem { Label("Controls", systemImage: "star") }
        .tag("controls")
        .alert("Notice", isPresented: $showAlert) {
            Button("OK") { showAlert = false }
        } message: {
            Text("Alert body")
        }
    }
    var layout: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Group {
                    Text("Layout")
                        .font(.title2)
                    LazyVStack(alignment: .leading) {
                        ForEach(items) { item in
                            Text(item.name)
                        }
                    }
                    LazyHStack {
                        Text("A")
                        Text("B")
                    }
                    Grid {
                        GridRow {
                            Text("R1C1")
                            Text("R1C2")
                        }
                        GridRow {
                            Text("R2C1")
                            Text("R2C2")
                        }
                    }
                    ViewThatFits {
                        Text("Fits")
                        Text("Fallback")
                    }
                    GeometryReader { proxy in
                        Text("W \(Int(proxy.size.width))")
                    }
                    .frame(height: 24)
                }
                Group {
                    GroupBox("Box") {
                        Text("Inside")
                    }
                    LabeledContent("Name", value: "Ada")
                    DisclosureGroup("More", isExpanded: $expanded) {
                        Text("Hidden details")
                    }
                    ContentUnavailableView("Empty", systemImage: "star", description: Text("Nothing here"))
                    AnyView(Text("AnyView"))
                    AsyncImage(url: URL(string: "https://example.com/missing.png"))
                    LinearGradient(colors: [.blue, .teal], startPoint: .leading, endPoint: .trailing)
                        .frame(height: 24)
                        .cornerRadius(8)
                    RoundedRectangle(cornerRadius: 8)
                        .fill(.thinMaterial)
                        .frame(height: 24)
                    Ellipse()
                        .fill(Color.mint)
                        .frame(width: 44, height: 28)
                    Color.indigo
                        .frame(height: 16)
                }
            }
            .padding()
        }
        .tag("layout")
    }
    var chrome: some View {
        Form {
            Section("Search") {
                TextField("Query", text: $query)
            } footer: {
                Text("Footer")
            }
            Section {
                Button("Dialog") { showDialog = true }
                Button("Sheet") { showSheet = true }
                Text(CLLocationManager().authorizationStatus == .authorizedWhenInUse ? "Location ready" : "Location off")
            }
        }
        .searchable(text: $query, prompt: "Find")
        .refreshable {}
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add") {}
            }
        }
        .confirmationDialog("Pick", isPresented: $showDialog) {
            Button("Close") { showDialog = false }
        }
        .sheet(isPresented: $showSheet) {
            VStack {
                Text("Sheet")
                Button("Close") { showSheet = false }
            }
            .padding()
        }
        .tag("chrome")
    }
}

extension LabeledContent where Label == Text, Content == Text {
    public init(_ title: String, value: String) {
        self.init(title) { Text(value) }
    }
}
