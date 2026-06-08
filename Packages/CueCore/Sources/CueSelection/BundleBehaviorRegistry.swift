import Foundation

public struct BundleBehavior: Equatable, Sendable {
    public let isBrowserLike: Bool
    public let mouseUpDelay: Duration
    public let prefersAggressiveClipboardFallback: Bool

    public init(
        isBrowserLike: Bool,
        mouseUpDelay: Duration,
        prefersAggressiveClipboardFallback: Bool
    ) {
        self.isBrowserLike = isBrowserLike
        self.mouseUpDelay = mouseUpDelay
        self.prefersAggressiveClipboardFallback = prefersAggressiveClipboardFallback
    }
}

public struct BundleBehaviorRegistry: Sendable {
    private let browserLikeBundleIDs: Set<String>
    private let defaultBehavior: BundleBehavior
    private let browserLikeBehavior: BundleBehavior

    public init(
        browserLikeBundleIDs: Set<String> = BundleBehaviorRegistry.defaultBrowserLikeBundleIDs,
        defaultBehavior: BundleBehavior = BundleBehavior(
            isBrowserLike: false,
            mouseUpDelay: .milliseconds(35),
            prefersAggressiveClipboardFallback: false
        ),
        browserLikeBehavior: BundleBehavior = BundleBehavior(
            isBrowserLike: true,
            mouseUpDelay: .milliseconds(80),
            prefersAggressiveClipboardFallback: true
        )
    ) {
        self.browserLikeBundleIDs = browserLikeBundleIDs
        self.defaultBehavior = defaultBehavior
        self.browserLikeBehavior = browserLikeBehavior
    }

    public func behavior(for bundleID: String?) -> BundleBehavior {
        guard let bundleID, browserLikeBundleIDs.contains(bundleID) else {
            return defaultBehavior
        }
        return browserLikeBehavior
    }

    public static let defaultBrowserLikeBundleIDs: Set<String> = [
        "com.openai.atlas",
        "com.apple.Safari",
        "com.google.Chrome",
        "com.microsoft.edgemac",
        "com.brave.Browser",
        "company.thebrowser.Browser",
        "org.mozilla.firefox"
    ]
}
