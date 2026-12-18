@_exported import CoreLocation
import SwiftUI

public struct MKCoordinateSpan: Equatable {
    public var latitudeDelta: CLLocationDegrees
    public var longitudeDelta: CLLocationDegrees
    public init(latitudeDelta: CLLocationDegrees, longitudeDelta: CLLocationDegrees) {
        self.latitudeDelta = latitudeDelta
        self.longitudeDelta = longitudeDelta
    }
}

public struct MKCoordinateRegion: Equatable {
    public var center: CLLocationCoordinate2D
    public var span: MKCoordinateSpan
    public init(center: CLLocationCoordinate2D, span: MKCoordinateSpan) {
        self.center = center
        self.span = span
    }
}

public struct MapCamera: Equatable {
    public var centerCoordinate: CLLocationCoordinate2D
    public var distance: CLLocationDistance
    public init(centerCoordinate: CLLocationCoordinate2D, distance: CLLocationDistance) {
        self.centerCoordinate = centerCoordinate
        self.distance = distance
    }
}

public struct MapCameraPosition: Equatable {
    public var region: MKCoordinateRegion?
    public static func region(_ region: MKCoordinateRegion) -> MapCameraPosition {
        MapCameraPosition(region: region)
    }
    public static var automatic: MapCameraPosition { MapCameraPosition(region: nil) }
    public static func camera(_ camera: MapCamera) -> MapCameraPosition {
        MapCameraPosition(region: MKCoordinateRegion(
            center: camera.centerCoordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.2, longitudeDelta: 0.2)
        ))
    }
}

public struct MapProxy {
    public func convert(_ point: CGPoint, from coordinateSpace: CoordinateSpace) -> CLLocationCoordinate2D? { nil }
}

public enum CoordinateSpace {
    case local
    case global
    case named(String)
}

public struct CGPoint {
    public var x: Double
    public var y: Double
    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct Marker: View {
    var title: String
    var coordinate: CLLocationCoordinate2D
    public init(_ title: String, coordinate: CLLocationCoordinate2D) {
        self.title = title
        self.coordinate = coordinate
    }
    public var body: Never { fatalError("Marker") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        var props = SceneProps()
        props.view = "Marker"
        props.text = title
        return SceneNode(id: ctx.path, kind: "text", props: props)
    }
}

public struct Map<Content: View>: View {
    var content: Content
    public init(position: Binding<MapCameraPosition>, @MapContentBuilder content: () -> Content) {
        self.content = content()
    }
    public init(position: Binding<MapCameraPosition>) where Content == EmptyView {
        self.content = EmptyView()
    }
    public var body: Never { fatalError("Map") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        let built = content.renderTree(ctx.child("content"))
        let children = mapChildren(built)
        var props = SceneProps()
        props.view = "Map"
        props.typeName = "Map"
        props.markers = children.compactMap { $0.props.text }
        return SceneNode(id: ctx.path, kind: "unsupported", props: props, children: children)
    }
}

public struct MapReader<Content: View>: View {
    var content: (MapProxy) -> Content
    public init(@ViewBuilder content: @escaping (MapProxy) -> Content) { self.content = content }
    public var body: Never { fatalError("MapReader") }
    public func renderTree(_ ctx: RenderContext) -> SceneNode {
        content(MapProxy()).renderTree(ctx)
    }
}

public typealias MapContent = View
public typealias MapContentBuilder = ViewBuilder

func mapChildren(_ node: SceneNode) -> [SceneNode] {
    if node.kind == "group" || node.kind == "empty" || node.kind == "foreach" {
        return node.children.flatMap(mapChildren)
    }
    return [node]
}
