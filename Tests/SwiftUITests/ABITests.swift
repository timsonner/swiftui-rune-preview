import PreviewRuntime
import SwiftUI
import XCTest

final class ABITests: XCTestCase {
    func testCreateAndRender() {
        XCTAssertEqual(preview_abi_version(), 1)
        PreviewCatalog.register(name: "ABI", id: "ABI") { Text("abi-ready") }
        PreviewCatalog.prefer("ABI")
        let config = "{\"preview\":\"ABI\",\"colorScheme\":\"light\"}"
        let handle = config.withCString { preview_create($0) }
        XCTAssertNotNil(handle)
        let ptr = preview_render(handle)
        XCTAssertNotNil(ptr)
        let text = String(cString: ptr!)
        XCTAssertTrue(text.contains("abi-ready"), text)
        XCTAssertTrue(text.contains("\"kind\":\"text\""), text)
        let statePtr = preview_state(handle)
        XCTAssertNotNil(statePtr)
        let state = String(cString: statePtr!)
        XCTAssertTrue(state.contains("boxes"), state)
        preview_restore(handle, "{\"boxes\":{}}")
        preview_shutdown(handle)
    }
}
