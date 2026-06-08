import CueTranslationDomain
import Foundation
import Testing

struct PlatformSignalMapperTests {
    @Test(arguments: PlatformSignalKind.allCases)
    func mapsEverySignalToDismiss(_ kind: PlatformSignalKind) {
        let mapper = PlatformSignalMapper()
        let signal = PlatformSignal(kind: kind, observedAt: Date())

        let action = mapper.map(signal)

        #expect(action == .dismiss(kind))
    }
}
