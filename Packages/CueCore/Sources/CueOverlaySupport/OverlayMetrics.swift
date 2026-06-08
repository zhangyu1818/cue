import CoreGraphics

/// Shared layout metrics for the floating overlays.
public enum OverlayMetrics {
    /// Transparent inset between the panel edge and the glass content. The panel is
    /// sized larger than its visible glass so the Liquid Glass edge highlight and
    /// shadow have room to render instead of being clipped at the window bounds.
    public static let contentInset: CGFloat = 28
}
