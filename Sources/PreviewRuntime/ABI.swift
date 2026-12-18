import Foundation
import Glibc
import SwiftUI

final class GuestBox {
    var session: PreviewSession
    var last: UnsafeMutablePointer<CChar>?
    init(session: PreviewSession) { self.session = session }
    func publish(_ text: String) -> UnsafeMutablePointer<CChar>? {
        if let last { free(last) }
        let copy = strdup(text)
        last = copy
        return copy
    }
}

@_cdecl("preview_abi_version")
public func preview_abi_version() -> UInt32 { 1 }

@_cdecl("preview_create")
public func preview_create(_ json: UnsafePointer<CChar>?) -> UnsafeMutableRawPointer? {
    let text = json.map { String(cString: $0) } ?? "{}"
    let config = PreviewConfig(json: text)
    let factory = PreviewCatalog.resolve(config: config)
    let session = PreviewSession(anyView: factory, config: config)
    return Unmanaged.passRetained(GuestBox(session: session)).toOpaque()
}

@_cdecl("preview_render")
public func preview_render(_ handle: UnsafeMutableRawPointer?) -> UnsafeMutablePointer<CChar>? {
    guard let handle else { return nil }
    let box = Unmanaged<GuestBox>.fromOpaque(handle).takeUnretainedValue()
    return box.publish(box.session.renderJSON())
}

@_cdecl("preview_event")
public func preview_event(_ handle: UnsafeMutableRawPointer?, _ json: UnsafePointer<CChar>?) -> UnsafeMutablePointer<CChar>? {
    guard let handle else { return nil }
    let box = Unmanaged<GuestBox>.fromOpaque(handle).takeUnretainedValue()
    let text = json.map { String(cString: $0) } ?? "{}"
    return box.publish(box.session.handleJSON(text))
}

@_cdecl("preview_state")
public func preview_state(_ handle: UnsafeMutableRawPointer?) -> UnsafeMutablePointer<CChar>? {
    guard let handle else { return nil }
    let box = Unmanaged<GuestBox>.fromOpaque(handle).takeUnretainedValue()
    return box.publish(box.session.exportStateJSON())
}

@_cdecl("preview_restore")
public func preview_restore(_ handle: UnsafeMutableRawPointer?, _ json: UnsafePointer<CChar>?) {
    guard let handle else { return }
    let box = Unmanaged<GuestBox>.fromOpaque(handle).takeUnretainedValue()
    let text = json.map { String(cString: $0) } ?? "{}"
    box.session.importStateJSON(text)
}

@_cdecl("preview_shutdown")
public func preview_shutdown(_ handle: UnsafeMutableRawPointer?) {
    guard let handle else { return }
    let box = Unmanaged<GuestBox>.fromOpaque(handle).takeRetainedValue()
    if let last = box.last { free(last) }
}

@_cdecl("preview_free")
public func preview_free(_ ptr: UnsafeMutablePointer<CChar>?) {
    free(ptr)
}

public func previewKeepABI() -> UInt32 { preview_abi_version() }
