import CueSelection
import Testing

struct BundleBehaviorRegistryTests {
    @Test
    func atlasUsesBrowserStyleBehavior() {
        let registry = BundleBehaviorRegistry()

        let behavior = registry.behavior(for: "com.openai.atlas")

        #expect(behavior.isBrowserLike)
        #expect(behavior.mouseUpDelay == .milliseconds(80))
        #expect(behavior.prefersAggressiveClipboardFallback)
    }

    @Test
    func defaultBehaviorIsConservative() {
        let registry = BundleBehaviorRegistry()

        let behavior = registry.behavior(for: "com.example.NativeApp")

        #expect(!behavior.isBrowserLike)
        #expect(behavior.mouseUpDelay == .milliseconds(35))
        #expect(!behavior.prefersAggressiveClipboardFallback)
    }
}
