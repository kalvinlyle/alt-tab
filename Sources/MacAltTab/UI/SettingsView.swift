import AppKit
import ServiceManagement
import SwiftUI
import AltTabCore

struct SettingsView: View {
    @ObservedObject var settingsStore: SettingsStore
    @ObservedObject var permissions: PermissionsManager

    var body: some View {
        TabView {
            GeneralSettingsTab(settingsStore: settingsStore)
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            ControlsSettingsTab(settingsStore: settingsStore)
                .tabItem {
                    Label("Controls", systemImage: "keyboard")
                }

            AppearanceSettingsTab(settingsStore: settingsStore)
                .tabItem {
                    Label("Appearance", systemImage: "paintbrush")
                }

            BlacklistSettingsTab(settingsStore: settingsStore)
                .tabItem {
                    Label("Blacklist", systemImage: "hand.raised")
                }

            PermissionsSettingsTab(permissions: permissions)
                .tabItem {
                    Label("Permissions", systemImage: "lock.shield")
                }
        }
        .padding(16)
        .frame(width: 680, height: 520)
    }
}

// MARK: - General Tab

private struct GeneralSettingsTab: View {
    @ObservedObject var settingsStore: SettingsStore
    @State private var loginItemStatusMessage: String?

    var body: some View {
        Form {
            Section("Startup & Menu Bar") {
                Toggle("Launch MacAltTab at login", isOn: Binding(
                    get: { settingsStore.settings.launchAtLogin },
                    set: { enabled in
                        settingsStore.settings.launchAtLogin = enabled
                        updateLaunchAtLogin(enabled)
                    }
                ))

                if let msg = loginItemStatusMessage {
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Picker("Menu bar icon", selection: $settingsStore.settings.menuBarIconStyle) {
                    ForEach(MenuBarIconStyle.allCases) { style in
                        Text(style.label).tag(style)
                    }
                }
            }

            Section("Behavior") {
                HStack {
                    Text("Show switcher delay")
                    Spacer()
                    Slider(
                        value: Binding(
                            get: { Double(settingsStore.settings.showDelayMs) },
                            set: { settingsStore.settings.showDelayMs = Int($0.rounded()) }
                        ),
                        in: 0...400,
                        step: 20
                    )
                    .frame(width: 200)
                    Text("\(settingsStore.settings.showDelayMs) ms")
                        .monospacedDigit()
                        .frame(width: 56, alignment: .trailing)
                }
                Text("Quick tap-and-release switches immediately without flashing the overlay.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack {
                    Text("Fade-out animation")
                    Spacer()
                    Slider(
                        value: Binding(
                            get: { Double(settingsStore.settings.fadeOutAnimationMs) },
                            set: { settingsStore.settings.fadeOutAnimationMs = Int($0.rounded()) }
                        ),
                        in: 0...250,
                        step: 10
                    )
                    .frame(width: 200)
                    Text("\(settingsStore.settings.fadeOutAnimationMs) ms")
                        .monospacedDigit()
                        .frame(width: 56, alignment: .trailing)
                }

                Picker("Live search bar", selection: $settingsStore.settings.searchActivationMode) {
                    ForEach(SearchActivationMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }

                Toggle("Select window on mouse hover", isOn: $settingsStore.settings.hoverToSelect)
            }

            Section {
                HStack {
                    Spacer()
                    Button("Reset All Settings to Defaults", role: .destructive) {
                        settingsStore.resetToDefaults()
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func updateLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
                loginItemStatusMessage = "Registered MacAltTab to launch at login."
            } else {
                try SMAppService.mainApp.unregister()
                loginItemStatusMessage = "Removed MacAltTab from login items."
            }
        } catch {
            loginItemStatusMessage = "Move MacAltTab.app to /Applications to enable Launch at Login (\(error.localizedDescription))."
        }
    }
}

// MARK: - Controls (Multiple Shortcuts — All Unlocked!)

private struct ControlsSettingsTab: View {
    @ObservedObject var settingsStore: SettingsStore
    @State private var selectedProfileID: String = ShortcutProfile.defaultProfiles[0].id

    private var selectedIndex: Int? {
        settingsStore.settings.shortcuts.firstIndex { $0.id == selectedProfileID }
    }

    var body: some View {
        HStack(spacing: 14) {
            // Left sidebar: all 5 unlocked shortcuts
            List(selection: $selectedProfileID) {
                ForEach(settingsStore.settings.shortcuts) { profile in
                    HStack {
                        Circle()
                            .fill(profile.isEnabled ? Color.green : Color.secondary.opacity(0.35))
                            .frame(width: 8, height: 8)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(profile.name)
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                            Text(profile.combo.displayString)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tag(profile.id)
                }
            }
            .listStyle(.bordered)
            .frame(width: 225)

            // Right detail editor
            if let idx = selectedIndex {
                let binding = $settingsStore.settings.shortcuts[idx]
                Form {
                    Section("Shortcut Trigger") {
                        Toggle("Enable this shortcut", isOn: binding.isEnabled)
                        TextField("Profile name", text: binding.name)

                        HStack {
                            Text("Key combination")
                            Spacer()
                            ShortcutRecorderButton(combo: binding.combo)
                        }

                        Toggle("Open directly in Search mode", isOn: binding.openInSearchMode)
                    }

                    Section("Show Windows From") {
                        Picker("Applications", selection: binding.appsFilter) {
                            ForEach(AppsFilter.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        Picker("Spaces", selection: binding.spacesFilter) {
                            ForEach(SpacesFilter.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        Picker("Screens", selection: binding.screensFilter) {
                            ForEach(ScreensFilter.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        Picker("Minimized windows", selection: binding.minimizedFilter) {
                            ForEach(WindowStateFilter.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        Picker("Hidden apps", selection: binding.hiddenFilter) {
                            ForEach(WindowStateFilter.allCases) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        Toggle("Include fullscreen windows", isOn: binding.showFullscreen)
                    }

                    Section("Ordering & Style Override") {
                        Picker("Window order", selection: binding.windowOrder) {
                            ForEach(WindowOrder.allCases) { order in
                                Text(order.label).tag(order)
                            }
                        }

                        Picker("Style override", selection: Binding<String>(
                            get: { binding.styleOverride.wrappedValue?.rawValue ?? "default" },
                            set: { val in
                                binding.styleOverride.wrappedValue = SwitcherStyle(rawValue: val)
                            }
                        )) {
                            Text("Use Appearance default").tag("default")
                            ForEach(SwitcherStyle.allCases) { style in
                                Text(style.label).tag(style.rawValue)
                            }
                        }
                    }
                }
                .formStyle(.grouped)
            }
        }
    }
}

private struct ShortcutRecorderButton: View {
    @Binding var combo: ShortcutCombo
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        Button {
            if isRecording {
                stopRecording()
            } else {
                startRecording()
            }
        } label: {
            Text(isRecording ? "Press shortcut…" : combo.displayString)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .frame(minWidth: 110)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
        }
        .buttonStyle(.borderedProminent)
        .tint(isRecording ? .orange : .accentColor)
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording() {
        isRecording = true
        ShortcutManager.shared.setPausedForRecording(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == KeyCode.escape {
                stopRecording()
                return nil
            }
            var mods: ModifierFlags = []
            if event.modifierFlags.contains(.option) { mods.insert(.option) }
            if event.modifierFlags.contains(.command) { mods.insert(.command) }
            if event.modifierFlags.contains(.control) { mods.insert(.control) }
            if event.modifierFlags.contains(.shift) { mods.insert(.shift) }

            guard !mods.isEmpty else {
                return nil
            }
            combo = ShortcutCombo(holdModifiers: mods, keyCode: event.keyCode)
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        ShortcutManager.shared.setPausedForRecording(false)
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}

// MARK: - Appearance Tab (All Styles & Auto-Size Unlocked!)

private struct AppearanceSettingsTab: View {
    @ObservedObject var settingsStore: SettingsStore

    var body: some View {
        Form {
            Section("Style & Theme") {
                Picker("Switcher style", selection: $settingsStore.settings.appearance.style) {
                    ForEach(SwitcherStyle.allCases) { style in
                        Text(style.label).tag(style)
                    }
                }
                .pickerStyle(.segmented)

                Text(settingsStore.settings.appearance.style.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Picker("Theme", selection: $settingsStore.settings.appearance.theme) {
                    ForEach(SwitcherTheme.allCases) { theme in
                        Text(theme.label).tag(theme)
                    }
                }

                Picker("Show switcher on", selection: $settingsStore.settings.appearance.showOnScreen) {
                    ForEach(ShowOnScreen.allCases) { screen in
                        Text(screen.label).tag(screen)
                    }
                }
            }

            Section("Thumbnails & Sizing") {
                Toggle("Auto-size thumbnails to fit screen", isOn: $settingsStore.settings.appearance.autoSizeThumbnails)

                if settingsStore.settings.appearance.autoSizeThumbnails {
                    Stepper(
                        "Maximum rows: \(settingsStore.settings.appearance.maxRows)",
                        value: $settingsStore.settings.appearance.maxRows,
                        in: 1...8
                    )
                } else {
                    HStack {
                        Text("Thumbnail width")
                        Spacer()
                        Slider(value: $settingsStore.settings.appearance.manualThumbnailWidth, in: 140...380, step: 10)
                            .frame(width: 200)
                        Text("\(Int(settingsStore.settings.appearance.manualThumbnailWidth)) px")
                            .monospacedDigit()
                            .frame(width: 56, alignment: .trailing)
                    }

                    HStack {
                        Text("Thumbnail height")
                        Spacer()
                        Slider(value: $settingsStore.settings.appearance.manualThumbnailHeight, in: 100...260, step: 8)
                            .frame(width: 200)
                        Text("\(Int(settingsStore.settings.appearance.manualThumbnailHeight)) px")
                            .monospacedDigit()
                            .frame(width: 56, alignment: .trailing)
                    }
                }

                HStack {
                    Text("App icon size")
                    Spacer()
                    Slider(value: $settingsStore.settings.appearance.appIconSize, in: 36...88, step: 4)
                        .frame(width: 200)
                    Text("\(Int(settingsStore.settings.appearance.appIconSize)) px")
                        .monospacedDigit()
                        .frame(width: 56, alignment: .trailing)
                }

                HStack {
                    Text("Title font size")
                    Spacer()
                    Slider(value: $settingsStore.settings.appearance.titleFontSize, in: 10...16, step: 1)
                        .frame(width: 200)
                    Text("\(Int(settingsStore.settings.appearance.titleFontSize)) pt")
                        .monospacedDigit()
                        .frame(width: 56, alignment: .trailing)
                }
            }

            Section("Badges & Hover Controls") {
                Toggle("Show app icon on thumbnail headers", isOn: $settingsStore.settings.appearance.showAppBadges)
                Toggle("Show Minimized / Hidden / Fullscreen badges", isOn: $settingsStore.settings.appearance.showStatusBadges)
                Toggle("Show Close & Minimize buttons on hover", isOn: $settingsStore.settings.appearance.showHoverActions)
                Toggle("Show window count badges in App Icons style", isOn: $settingsStore.settings.appearance.showWindowCountOnIcons)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Blacklist Tab

private struct BlacklistSettingsTab: View {
    @ObservedObject var settingsStore: SettingsStore
    @State private var manualBundleID: String = ""
    @State private var manualAppName: String = ""

    private var runningRegularApps: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                TextField("Bundle ID (e.g. com.apple.finder)", text: $manualBundleID)
                    .textFieldStyle(.roundedBorder)
                TextField("App Name", text: $manualAppName)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 140)
                Button("Add") {
                    let bid = manualBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !bid.isEmpty else { return }
                    let name = manualAppName.trimmingCharacters(in: .whitespacesAndNewlines)
                    settingsStore.settings.blacklist.append(
                        BlacklistRule(bundleIdentifier: bid, appName: name.isEmpty ? bid : name)
                    )
                    manualBundleID = ""
                    manualAppName = ""
                }

                Menu("Add Running App") {
                    ForEach(runningRegularApps, id: \.processIdentifier) { app in
                        if let bid = app.bundleIdentifier {
                            Button(app.localizedName ?? bid) {
                                guard !settingsStore.settings.blacklist.contains(where: { $0.bundleIdentifier == bid }) else {
                                    return
                                }
                                settingsStore.settings.blacklist.append(
                                    BlacklistRule(bundleIdentifier: bid, appName: app.localizedName ?? bid)
                                )
                            }
                        }
                    }
                }
                .frame(width: 150)
            }

            List {
                ForEach($settingsStore.settings.blacklist) { $rule in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rule.appName)
                                .font(.system(size: 12.5, weight: .semibold))
                            Text(rule.bundleIdentifier)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()

                        Picker("Hide", selection: $rule.hideMode) {
                            ForEach(BlacklistHideMode.allCases) { mode in
                                Text(mode.label).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 135)

                        Picker("Shortcuts", selection: $rule.ignoreMode) {
                            ForEach(BlacklistIgnoreMode.allCases) { mode in
                                Text(mode.label).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 150)

                        Button(role: .destructive) {
                            settingsStore.settings.blacklist.removeAll { $0.id == rule.id }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.vertical, 2)
                }
            }
            .listStyle(.bordered)
        }
    }
}

// MARK: - Permissions Tab

private struct PermissionsSettingsTab: View {
    @ObservedObject var permissions: PermissionsManager

    var body: some View {
        PermissionsContentView(permissions: permissions)
    }
}
