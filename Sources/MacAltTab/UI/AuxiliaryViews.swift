import AppKit
import SwiftUI
import AltTabCore

struct PermissionsContentView: View {
    @ObservedObject var permissions: PermissionsManager

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("MacAltTab Permissions")
                .font(.title2.bold())

            Text("MacAltTab uses standard macOS permissions locally on your Mac to intercept Command+Tab / Option+Tab shortcuts, focus windows, and capture live previews.")
                .font(.callout)
                .foregroundStyle(.secondary)

            permissionCard(
                title: "Accessibility (Required)",
                subtitle: "Needed for global shortcuts (⌘Tab, ⌥Tab), reading window titles, and focusing/minimizing/closing windows.",
                granted: permissions.accessibilityGranted,
                onPrompt: { permissions.requestAccessibilityPrompt() },
                onOpenSettings: { permissions.openAccessibilitySettings() }
            )

            permissionCard(
                title: "Screen Recording (Recommended)",
                subtitle: "Needed to capture live window thumbnails. Without it, MacAltTab still switches apps and windows using app icons.",
                granted: permissions.screenRecordingGranted,
                onPrompt: { permissions.requestScreenRecordingPrompt() },
                onOpenSettings: { permissions.openScreenRecordingSettings() }
            )

            Spacer()

            HStack {
                Text("Changes take effect automatically once enabled in System Settings.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Refresh Status") {
                    permissions.refresh()
                }
            }
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 330)
    }

    private func permissionCard(
        title: String,
        subtitle: String,
        granted: Bool,
        onPrompt: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: granted ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 26))
                .foregroundStyle(granted ? .green : .orange)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title)
                        .font(.headline)
                    Text(granted ? "Granted" : "Not Granted")
                        .font(.caption.bold())
                        .foregroundStyle(granted ? .green : .orange)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background((granted ? Color.green : Color.orange).opacity(0.15), in: Capsule())
                }
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if !granted {
                VStack(spacing: 6) {
                    Button("Request", action: onPrompt)
                        .buttonStyle(.borderedProminent)
                    Button("Open Settings", action: onOpenSettings)
                        .buttonStyle(.bordered)
                }
            }
        }
        .padding(14)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct AboutView: View {
    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: AppIconGenerator.appIcon(size: 96))
                .resizable()
                .frame(width: 84, height: 84)

            Text("MacAltTab")
                .font(.title.bold())

            Text("Version 1.0.0 — All Features Unlocked")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text("Made using Gemini 4 Neon · MIT License")
                .font(.caption)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 6) {
                featureRow("⌘Tab & ⌥Tab fast app & window switching")
                featureRow("5 independent customizable shortcut profiles")
                featureRow("Live fuzzy search across apps and window titles")
                featureRow("Thumbnails (with Auto-Size), App Icons & Titles styles")
                featureRow("Quick window actions: Close, Minimize, Hide, Quit")
                featureRow("Zero trial limits, zero subscriptions, 100% local")
            }
            .padding(12)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .padding(24)
        .frame(width: 390)
    }

    private func featureRow(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.system(size: 12))
            Text(text)
                .font(.system(size: 12))
        }
    }
}

struct DebugLogsView: View {
    @ObservedObject var logger: DebugLogger

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Debug Logs (\(logger.entries.count))")
                    .font(.headline)
                Spacer()
                Button("Copy All") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(logger.exportText(), forType: .string)
                }
                Button("Export…") {
                    let panel = NSSavePanel()
                    panel.nameFieldStringValue = "MacAltTab-debug.log"
                    if panel.runModal() == .OK, let url = panel.url {
                        try? logger.exportText().write(to: url, atomically: true, encoding: .utf8)
                    }
                }
                Button("Clear", role: .destructive) {
                    logger.clear()
                }
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(logger.entries) { entry in
                        Text(entry.formattedLine)
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(8)
            }
            .background(Color.black.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .padding(16)
        .frame(width: 640, height: 420)
    }
}
