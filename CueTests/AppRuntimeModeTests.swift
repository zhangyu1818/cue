@testable import CueAppSupport
import Testing

@MainActor
struct AppRuntimeModeTests {
    @Test
    func disablesSelectionMonitoringForExplicitUITestEnvironment() {
        let mode = AppRuntimeMode(environment: ["CUE_UI_TESTING": "1"])
        #expect(mode.isExplicitUITesting)
        #expect(mode.isUITesting)
        #expect(!mode.shouldStartSelectionMonitoring)
        #expect(!mode.usesProductionScenes)
    }

    @Test
    func disablesSelectionMonitoringForXCTestEnvironment() {
        let mode = AppRuntimeMode(environment: ["XCTestConfigurationFilePath": "/tmp/test.xctestconfiguration"])
        #expect(mode.isXCTestProcess)
        #expect(mode.isUITesting)
        #expect(!mode.shouldStartSelectionMonitoring)
        #expect(!mode.usesProductionScenes)
    }

    @Test
    func enablesSelectionMonitoringForNormalLaunch() {
        let mode = AppRuntimeMode(environment: [:])
        #expect(!mode.isExplicitUITesting)
        #expect(!mode.isXCTestProcess)
        #expect(mode.shouldStartSelectionMonitoring)
        #expect(mode.usesProductionScenes)
    }
}
