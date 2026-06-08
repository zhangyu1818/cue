import CueSelection
import CueShared

struct StubSnapshotReader: SelectionSnapshotReading {
    let snapshot: SelectionSnapshot

    func readCurrentSelection(request: SelectionReadRequest) -> SelectionSnapshot {
        snapshot
    }
}
