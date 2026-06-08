import CueShared
import SwiftUI

public struct TranslateMenuView: View {
    public let presets: [PromptPreset]
    public let contentInset: CGFloat
    public let onSelect: (PromptPreset) -> Void

    public init(
        presets: [PromptPreset],
        contentInset: CGFloat = OverlayMetrics.contentInset,
        onSelect: @escaping (PromptPreset) -> Void
    ) {
        self.presets = presets
        self.contentInset = contentInset
        self.onSelect = onSelect
    }

    public var body: some View {
        glassContent
            .accessibilityLabel("Translation menu")
    }

    private var glassContent: some View {
        menuContent
            .glassEffect(.regular, in: .rect(cornerRadius: 8))
            .padding(contentInset)
    }

    private var menuContent: some View {
        HStack(spacing: 0) {
            ForEach(Array(presets.enumerated()), id: \.element.id) { index, preset in
                if index > 0 {
                    Divider()
                }
                Button {
                    onSelect(preset)
                } label: {
                    Text(preset.name)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
