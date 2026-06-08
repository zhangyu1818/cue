import SwiftUI

public enum TranslationResultContent: Equatable, Sendable {
    case loading
    case result(String)
    case failure(String)
}

public struct TranslationResultView: View {
    public static func controlTitles(for content: TranslationResultContent) -> [String] {
        switch content {
        case .result:
            ["Copy"]
        case .loading, .failure:
            []
        }
    }

    public let content: TranslationResultContent
    public let contentInset: CGFloat
    public let onCopy: (() -> Void)?

    public init(
        content: TranslationResultContent,
        contentInset: CGFloat = OverlayMetrics.contentInset,
        onCopy: (() -> Void)?
    ) {
        self.content = content
        self.contentInset = contentInset
        self.onCopy = onCopy
    }

    public var body: some View {
        glassContainer
    }

    private var glassContainer: some View {
        contentView
            .glassEffect(.regular, in: .rect(cornerRadius: 16))
            .padding(contentInset)
    }

    private var contentView: some View {
        Group {
            switch content {
            case .loading:
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Translating…")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)

            case let .result(text):
                VStack(alignment: .leading, spacing: 8) {
                    ScrollView(.vertical) {
                        Text(text)
                            .font(.system(size: 13))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let onCopy {
                        HStack {
                            Spacer()
                            Button("Copy", systemImage: "doc.on.doc") {
                                onCopy()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }
                .padding(14)

            case let .failure(message):
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                    Text(message)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Translation failed: \(message)")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
