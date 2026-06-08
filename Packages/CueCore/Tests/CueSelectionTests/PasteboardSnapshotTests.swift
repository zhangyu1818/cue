import AppKit
@testable import CueSelection
import Foundation
import Testing

@MainActor
@Suite(.serialized)
struct PasteboardSnapshotTests {
    @Test
    func restoresAllPasteboardItemsAndTypes() throws {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name(UUID().uuidString))
        let firstItem = NSPasteboardItem()
        firstItem.setString("hello", forType: .string)
        firstItem.setData(Data([0x01, 0x02, 0x03]), forType: NSPasteboard.PasteboardType("com.example.binary"))

        let secondItem = NSPasteboardItem()
        secondItem.setString("world", forType: NSPasteboard.PasteboardType("com.example.second"))

        pasteboard.clearContents()
        pasteboard.writeObjects([firstItem, secondItem])

        let snapshot = try #require(PasteboardSnapshot.capture(from: pasteboard))

        pasteboard.clearContents()
        pasteboard.setString("changed", forType: .string)

        snapshot.restore(to: pasteboard)

        let restoredItems = try #require(pasteboard.pasteboardItems)
        #expect(restoredItems.count == 2)
        #expect(restoredItems[0].string(forType: .string) == "hello")
        #expect(
            restoredItems[0].data(forType: NSPasteboard.PasteboardType("com.example.binary")) ==
                Data([0x01, 0x02, 0x03])
        )
        #expect(restoredItems[1].string(forType: NSPasteboard.PasteboardType("com.example.second")) == "world")
    }
}
