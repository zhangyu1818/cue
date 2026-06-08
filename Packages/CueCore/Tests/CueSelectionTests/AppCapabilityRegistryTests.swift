import CueSelection
import Testing

struct AppCapabilityRegistryTests {
    @Test
    func cachesRecordedUnsupportedCapabilities() {
        let registry = AppCapabilityRegistry()

        registry.recordUnsupported(.textMarkers, for: "com.example.app")
        registry.recordUnsupported(.clipboardFallback, for: "com.example.app")

        let capabilities = registry.capabilities(for: "com.example.app")

        #expect(!capabilities.supportsTextMarkers)
        #expect(!capabilities.allowsClipboardFallback)
        #expect(capabilities.supportsBoundsForRange)
    }

    @Test
    func atlasDefaultsPreserveAXAndClipboardFallback() {
        let registry = AppCapabilityRegistry()

        let capabilities = registry.capabilities(for: "com.openai.atlas")

        #expect(capabilities.allowsClipboardFallback)
        #expect(capabilities.supportsTextMarkers)
        #expect(capabilities.supportsBoundsForRange)
    }

    @Test
    func unknownBundleIDReturnsAllEnabledDefaults() {
        let registry = AppCapabilityRegistry()

        let capabilities = registry.capabilities(for: "com.unknown.app")

        #expect(capabilities == AppCapabilities())
    }

    @Test
    func queryingUnknownBundleIDIsPureAndHasNoSideEffects() {
        let registry = AppCapabilityRegistry()

        _ = registry.capabilities(for: "com.unknown.app")
        _ = registry.capabilities(for: "com.unknown.app")
        registry.recordUnsupported(.textMarkers, for: "com.unknown.app")

        let capabilities = registry.capabilities(for: "com.unknown.app")

        #expect(!capabilities.supportsTextMarkers)
        #expect(capabilities.supportsBoundsForRange)
        #expect(capabilities.allowsClipboardFallback)
    }

    @Test
    func recordUnsupportedReflectsInSubsequentQuery() {
        let registry = AppCapabilityRegistry()

        registry.recordUnsupported(.boundsForRange, for: "com.example.app")

        let capabilities = registry.capabilities(for: "com.example.app")

        #expect(!capabilities.supportsBoundsForRange)
        #expect(capabilities.supportsTextMarkers)
        #expect(capabilities.allowsClipboardFallback)
    }

    @Test
    func nilBundleIDReturnsDefaults() {
        let registry = AppCapabilityRegistry()

        #expect(registry.capabilities(for: nil) == AppCapabilities())
    }
}
