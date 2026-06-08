import CueShared
import CueTranslationDomain
import Foundation
import Testing

struct MenuSessionReducerTests {
    @Test
    func reliableSelectionProducesMenuState() {
        let reducer = SessionReducer()
        let snapshot = SelectionSnapshot(
            sourceAppPID: 1,
            sourceBundleID: "com.example.app",
            capturedAt: Date(),
            selectedText: "hello",
            selectedRange: TextSelectionRange(location: 0, length: 5),
            anchorRect: .init(x: 1, y: 1, width: 10, height: 10),
            reliability: .reliable
        )

        let state = reducer.state(for: .available(snapshot))

        guard case let .menu(presentation) = state else {
            Issue.record("Expected menu state, got \(state)")
            return
        }

        #expect(presentation.selection == snapshot)
    }
}
