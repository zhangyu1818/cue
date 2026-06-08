import CueShared
import Foundation

@MainActor
public protocol SelectionMonitoring: AnyObject, Sendable {
    func events() -> AsyncStream<SelectionEvent>
    func invalidateCurrentSelection()
    func stop()
}

public extension SelectionMonitoring {
    func invalidateCurrentSelection() {}
}
