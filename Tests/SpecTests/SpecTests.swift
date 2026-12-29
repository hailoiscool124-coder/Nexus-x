import AIKit
import OpenUI
import XCTest

final class SpecTests: XCTestCase {
    // Writes the component list the server builds its prompt from.
    @MainActor func testExportSpec() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        try exportSpec(AILibrary.library, to: root.appendingPathComponent("openui-spec.json"))
    }
}
