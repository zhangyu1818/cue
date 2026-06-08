import AppKit
import CueAppSupport
import CueShared
import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: ProviderSettingsStore
    @ObservedObject var coordinator: AppCoordinator

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                GlassEffectContainer(spacing: 16) {
                    VStack(spacing: 16) {
                        providerCard
                        promptsCard
                    }
                }
                .padding(20)
                .padding(.top, 8)
            }

            accessibilityBar
        }
        .frame(minWidth: 480, maxWidth: 480, minHeight: 400)
        .background(.ultraThinMaterial)
        .background(WindowConfigurator())
    }

    private var providerCard: some View {
        VStack(spacing: 0) {
            settingsField(label: "Base URL") {
                TextField("https://api.openai.com/v1", text: $store.baseURL)
                    .textFieldStyle(.plain)
            }
            Divider().padding(.horizontal, 12)
            settingsField(label: "API Key") {
                SecureField("sk-...", text: $store.apiKey)
                    .textFieldStyle(.plain)
            }
            Divider().padding(.horizontal, 12)
            settingsField(label: "Model") {
                TextField("gpt-4o", text: $store.model)
                    .textFieldStyle(.plain)
            }
        }
        .glassEffect(.regular, in: .rect(cornerRadius: 12))
    }

    private var promptsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Prompts")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    store.prompts.append(PromptPreset(name: "New Preset", template: ""))
                } label: {
                    Label("Add preset", systemImage: "plus")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 4)

            ForEach($store.prompts) { $preset in
                presetRow(for: $preset)
                if preset.id != store.prompts.last?.id {
                    Divider().padding(.horizontal, 12)
                }
            }
        }
        .padding(.bottom, 8)
        .glassEffect(.regular, in: .rect(cornerRadius: 12))
    }

    private func presetRow(for preset: Binding<PromptPreset>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField("Preset name", text: preset.name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                Button {
                    store.prompts.removeAll { $0.id == preset.wrappedValue.id }
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .disabled(store.prompts.count <= 1)
            }
            TextEditor(text: preset.template)
                .font(.system(.callout, design: .monospaced))
                .scrollContentBackground(.hidden)
                .frame(minHeight: 64)
                .padding(8)
                .background(.quaternary.opacity(0.4), in: .rect(cornerRadius: 8))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
    }

    private var accessibilityBar: some View {
        HStack(spacing: 8) {
            Image(systemName: accessibilityStatusImage)
                .foregroundStyle(coordinator.isAccessibilityTrusted ? .green : .orange)
            Text(accessibilityStatusText)
                .font(.subheadline)
            Spacer()
            if !coordinator.isAccessibilityTrusted {
                Button("Grant Access") {
                    coordinator.promptForAccessibilityPermission()
                }
                .controlSize(.small)
            }
            Button("Refresh") {
                coordinator.refreshAccessibilityPermission()
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func settingsField(
        label: String,
        @ViewBuilder content: () -> some View
    ) -> some View {
        HStack {
            Text(label)
                .frame(width: 70, alignment: .trailing)
                .foregroundStyle(.secondary)
                .font(.subheadline)
            content()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var accessibilityStatusText: String {
        coordinator.isAccessibilityTrusted
            ? "Accessibility permission granted"
            : "Accessibility permission required"
    }

    private var accessibilityStatusImage: String {
        coordinator.isAccessibilityTrusted
            ? "checkmark.shield"
            : "exclamationmark.shield"
    }
}
