import SwiftUI

func folded(_ text: String) -> String {
    var out = ""
    for scalar in text.unicodeScalars {
        if scalar.value >= 65 && scalar.value <= 90 {
            out.unicodeScalars.append(UnicodeScalar(scalar.value + 32)!)
        } else {
            out.unicodeScalars.append(scalar)
        }
    }
    return out
}

struct Place: Identifiable {
    var id: String
    var name: String
    var city: String
}

struct PlaceDetail: View {
    var place: Place
    var body: some View {
        Text(place.name)
            .font(.title2)
            .navigationTitle(place.name)
    }
}

struct ContentView: View {
    @State var query = ""
    @State var alerts = true
    @State var starred = false
    @State var showAbout = false
    var places: [Place] {
        let all = [
            Place(id: "1", name: "Harbor", city: "Boise"),
            Place(id: "2", name: "Ridge", city: "Nampa"),
        ]
        let needle = folded(query)
        if needle.isEmpty { return all }
        return all.filter { folded($0.name).contains(needle) || folded($0.city).contains(needle) }
    }
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                TextField("Search", text: $query)
                    .padding(10)
                    .background(Color.secondarySystemBackground)
                    .cornerRadius(8)
                    .shadow(radius: 4, y: 2)
                List {
                    Section("Places") {
                        ForEach(places) { place in
                            NavigationLink(destination: PlaceDetail(place: place)) {
                                Label(place.name, systemImage: "mappin")
                            }
                        }
                    }
                }
                Toggle("Alerts", isOn: $alerts)
                Button(starred ? "Starred" : "Star") { starred.toggle() }
                    .buttonStyle(.bordered)
                Button("About") { showAbout = true }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
            }
            .padding()
            .navigationTitle("ClearAir")
        }
        .background(Color.systemBackground)
        .sheet(isPresented: $showAbout) {
            VStack(spacing: 12) {
                Text("About ClearAir")
                    .font(.title2)
                Button("Close") { showAbout = false }
            }
            .padding()
        }
    }
}
