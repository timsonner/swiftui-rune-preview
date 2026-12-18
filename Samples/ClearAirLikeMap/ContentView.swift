import MapKit
import SwiftUI

struct ContentView: View {
    var body: some View {
        Map(position: .constant(MapCameraPosition.region(MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 43.6, longitude: -116.2),
            span: MKCoordinateSpan(latitudeDelta: 0.2, longitudeDelta: 0.2)
        )))) {
            Marker("Boise", coordinate: CLLocationCoordinate2D(latitude: 43.6, longitude: -116.2))
        }
    }
}
