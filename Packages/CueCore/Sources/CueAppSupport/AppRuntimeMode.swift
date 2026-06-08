import Foundation

public struct AppRuntimeMode: Sendable {
    public let isExplicitUITesting: Bool
    public let isXCTestProcess: Bool
    public let isUITesting: Bool
    public let shouldStartSelectionMonitoring: Bool
    public let usesProductionScenes: Bool

    public init(environment: [String: String]) {
        isExplicitUITesting = environment["CUE_UI_TESTING"] == "1"
        isXCTestProcess = environment["XCTestConfigurationFilePath"] != nil
        isUITesting = isExplicitUITesting || isXCTestProcess
        shouldStartSelectionMonitoring = !isUITesting
        usesProductionScenes = !isUITesting
    }
}
