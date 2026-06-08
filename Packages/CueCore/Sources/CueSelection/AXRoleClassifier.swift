import Foundation

enum AXRoleClassifier {
    static let collectionRoles: Set<String> = [
        "AXOutline",
        "AXOutlineRow",
        "AXTable",
        "AXList",
        "AXRow",
        "AXColumn",
        "AXCell",
        "AXBrowser",
        "AXGrid"
    ]

    static func isTextualContext(forRole role: String?) -> Bool {
        guard let role else {
            return true
        }
        return !collectionRoles.contains(role)
    }
}
