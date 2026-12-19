import Foundation

public typealias CLLocationDegrees = Double
public typealias CLLocationDistance = Double
public typealias CLLocationAccuracy = Double
public typealias CLLocationDirection = Double
public typealias CLLocationSpeed = Double

public let kCLLocationAccuracyBest: CLLocationAccuracy = -1
public let kCLLocationAccuracyNearestTenMeters: CLLocationAccuracy = 10
public let kCLLocationAccuracyHundredMeters: CLLocationAccuracy = 100
public let kCLLocationAccuracyKilometer: CLLocationAccuracy = 1000
public let kCLLocationAccuracyBestForNavigation: CLLocationAccuracy = -2

public struct CLLocationCoordinate2D: Equatable, Hashable {
    public var latitude: CLLocationDegrees
    public var longitude: CLLocationDegrees
    public init(latitude: CLLocationDegrees, longitude: CLLocationDegrees) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct CLLocation: Equatable {
    public var coordinate: CLLocationCoordinate2D
    public var altitude: CLLocationDistance
    public var horizontalAccuracy: CLLocationAccuracy
    public var verticalAccuracy: CLLocationAccuracy
    public var timestamp: Date
    public init(latitude: CLLocationDegrees, longitude: CLLocationDegrees) {
        coordinate = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        altitude = 0
        horizontalAccuracy = kCLLocationAccuracyBest
        verticalAccuracy = kCLLocationAccuracyBest
        timestamp = Date()
    }
    public init(coordinate: CLLocationCoordinate2D, altitude: CLLocationDistance, horizontalAccuracy: CLLocationAccuracy, verticalAccuracy: CLLocationAccuracy, timestamp: Date) {
        self.coordinate = coordinate
        self.altitude = altitude
        self.horizontalAccuracy = horizontalAccuracy
        self.verticalAccuracy = verticalAccuracy
        self.timestamp = timestamp
    }
}

public enum CLAuthorizationStatus: Int32 {
    case notDetermined = 0
    case restricted = 1
    case denied = 2
    case authorizedAlways = 3
    case authorizedWhenInUse = 4
}

public enum CLAccuracyAuthorization: Int {
    case fullAccuracy = 0
    case reducedAccuracy = 1
}

public protocol CLLocationManagerDelegate: AnyObject {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager)
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation])
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error)
}

extension CLLocationManagerDelegate {
    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {}
    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {}
    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

public final class CLLocationManager {
    public weak var delegate: CLLocationManagerDelegate?
    public var desiredAccuracy: CLLocationAccuracy = kCLLocationAccuracyBest
    public var distanceFilter: CLLocationDistance = 0
    public var authorizationStatus: CLAuthorizationStatus = .authorizedWhenInUse
    public var accuracyAuthorization: CLAccuracyAuthorization = .fullAccuracy
    public var location: CLLocation? = CLLocation(latitude: 43.6150, longitude: -116.2023)
    public init() {}
    public func requestWhenInUseAuthorization() {
        authorizationStatus = .authorizedWhenInUse
        delegate?.locationManagerDidChangeAuthorization(self)
    }
    public func requestAlwaysAuthorization() {
        authorizationStatus = .authorizedAlways
        delegate?.locationManagerDidChangeAuthorization(self)
    }
    public func startUpdatingLocation() {
        if let location {
            delegate?.locationManager(self, didUpdateLocations: [location])
        }
    }
    public func stopUpdatingLocation() {}
    public func requestLocation() {
        startUpdatingLocation()
    }
}

public struct CLPlacemark: Equatable {
    public var location: CLLocation?
    public var name: String?
    public var locality: String?
    public var administrativeArea: String?
    public var country: String?
    public var postalCode: String?
    public var isoCountryCode: String?
    public init(location: CLLocation? = nil, name: String? = nil, locality: String? = nil, administrativeArea: String? = nil, country: String? = nil, postalCode: String? = nil, isoCountryCode: String? = nil) {
        self.location = location
        self.name = name
        self.locality = locality
        self.administrativeArea = administrativeArea
        self.country = country
        self.postalCode = postalCode
        self.isoCountryCode = isoCountryCode
    }
}

public final class CLGeocoder {
    public init() {}
    public func reverseGeocodeLocation(_ location: CLLocation, completionHandler: @escaping ([CLPlacemark]?, Error?) -> Void) {
        let mark = CLPlacemark(
            location: location,
            name: "Preview Place",
            locality: "Boise",
            administrativeArea: "ID",
            country: "United States",
            postalCode: "83702",
            isoCountryCode: "US"
        )
        completionHandler([mark], nil)
    }
    public func geocodeAddressString(_ addressString: String, completionHandler: @escaping ([CLPlacemark]?, Error?) -> Void) {
        let mark = CLPlacemark(
            location: CLLocation(latitude: 43.6150, longitude: -116.2023),
            name: addressString,
            locality: "Boise",
            administrativeArea: "ID",
            country: "United States",
            postalCode: "83702",
            isoCountryCode: "US"
        )
        completionHandler([mark], nil)
    }
}
