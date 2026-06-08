import Foundation

public protocol AlertVolumeControlling: Sendable {
    func currentAlertVolume() -> Int?
    func setAlertVolume(_ value: Int)
}

public extension AlertVolumeControlling {
    func withMutedAlertVolume<T>(
        isolation: isolated (any Actor)? = #isolation,
        _ body: () async -> T
    ) async -> T {
        guard let saved = currentAlertVolume() else { return await body() }
        setAlertVolume(0)
        defer { setAlertVolume(saved) }
        return await body()
    }
}

public struct SystemAlertVolumeControl: AlertVolumeControlling, Sendable {
    public init() {}

    public func currentAlertVolume() -> Int? {
        let script = NSAppleScript(source: "alert volume of (get volume settings)")
        var error: NSDictionary?
        guard let descriptor = script?.executeAndReturnError(&error), error == nil else {
            return nil
        }
        return Int(descriptor.int32Value)
    }

    public func setAlertVolume(_ value: Int) {
        let clamped = min(max(value, 0), 100)

        let script = NSAppleScript(source: "set volume alert volume \(clamped)")
        var error: NSDictionary?
        script?.executeAndReturnError(&error)
    }
}
