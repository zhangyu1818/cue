import AppKit
import Foundation

struct PasteboardSnapshot {
    struct Item {
        let entries: [(String, Data)]
    }

    let items: [Item]

    static func capture(from pasteboard: NSPasteboard) -> PasteboardSnapshot? {
        guard let pasteboardItems = pasteboard.pasteboardItems, !pasteboardItems.isEmpty else {
            return nil
        }

        let items = pasteboardItems.compactMap { item -> Item? in
            let entries = item.types.compactMap { type -> (String, Data)? in
                guard let data = item.data(forType: type) else {
                    return nil
                }
                return (type.rawValue, data)
            }
            guard !entries.isEmpty else {
                return nil
            }
            return Item(entries: entries)
        }

        guard !items.isEmpty else {
            return nil
        }
        return PasteboardSnapshot(items: items)
    }

    func restore(to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        let restoredItems = items.map { item in
            let pasteboardItem = NSPasteboardItem()
            for (rawType, data) in item.entries {
                pasteboardItem.setData(data, forType: NSPasteboard.PasteboardType(rawType))
            }
            return pasteboardItem
        }
        pasteboard.writeObjects(restoredItems)
    }
}
