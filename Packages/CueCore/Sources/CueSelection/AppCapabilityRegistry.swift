import Foundation

public enum SelectionCapability: Sendable {
    case textMarkers
    case boundsForRange
    case clipboardFallback
}

public struct AppCapabilities: Equatable, Sendable {
    public var supportsTextMarkers: Bool
    public var supportsBoundsForRange: Bool
    public var allowsClipboardFallback: Bool

    public init(
        supportsTextMarkers: Bool = true,
        supportsBoundsForRange: Bool = true,
        allowsClipboardFallback: Bool = true
    ) {
        self.supportsTextMarkers = supportsTextMarkers
        self.supportsBoundsForRange = supportsBoundsForRange
        self.allowsClipboardFallback = allowsClipboardFallback
    }
}

public final class AppCapabilityRegistry: @unchecked Sendable {
    private let lock = NSLock()
    private var storedCapabilities: [String: AppCapabilities]

    public init(storedCapabilities: [String: AppCapabilities] = [:]) {
        self.storedCapabilities = storedCapabilities
    }

    public func capabilities(for bundleID: String?) -> AppCapabilities {
        guard let bundleID else {
            return AppCapabilities()
        }

        lock.lock()
        defer { lock.unlock() }
        if let stored = storedCapabilities[bundleID] {
            return stored
        }

        return defaultCapabilities(for: bundleID)
    }

    public func recordUnsupported(_ capability: SelectionCapability, for bundleID: String?) {
        guard let bundleID else {
            return
        }

        lock.lock()
        defer { lock.unlock() }

        var capabilities = storedCapabilities[bundleID] ?? defaultCapabilities(for: bundleID)
        switch capability {
        case .textMarkers:
            capabilities.supportsTextMarkers = false
        case .boundsForRange:
            capabilities.supportsBoundsForRange = false
        case .clipboardFallback:
            capabilities.allowsClipboardFallback = false
        }
        storedCapabilities[bundleID] = capabilities
    }

    private func defaultCapabilities(for bundleID: String) -> AppCapabilities {
        if BundleBehaviorRegistry.defaultBrowserLikeBundleIDs.contains(bundleID) {
            return AppCapabilities(
                supportsTextMarkers: true,
                supportsBoundsForRange: true,
                allowsClipboardFallback: true
            )
        }

        return AppCapabilities()
    }
}
