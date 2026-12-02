import AppKit
import SwiftUI
import AltTabCore

struct VisualEffectBackdrop: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

struct SwitcherRootView: View {
    @ObservedObject var controller: SwitcherController
    @ObservedObject var settingsStore: SettingsStore
    @FocusState private var searchFieldFocused: Bool

    private var appearance: AppearanceSettings {
        settingsStore.settings.appearance
    }

    private var showSearchBar: Bool {
        settingsStore.settings.searchActivationMode == .alwaysVisible || controller.isSearchFocused
    }

    var body: some View {
        ZStack {
            VisualEffectBackdrop(material: .hudWindow, blendingMode: .behindWindow)

            VStack(spacing: 10) {
                headerBar

                if controller.displayedWindows.isEmpty {
                    emptyStateView
                } else {
                    switch controller.activeStyle {
                    case .thumbnails:
                        thumbnailsContent
                    case .appIcons:
                        appIconsContent
                    case .titles:
                        titlesContent
                    }
                }

                footerBar
            }
            .padding(14)
        }
        .clipShape(RoundedRectangle(cornerRadius: CGFloat(appearance.cornerRadius), style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CGFloat(appearance.cornerRadius), style: .continuous)
                .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
        )
        .onChange(of: controller.isSearchFocused) { _, focused in
            searchFieldFocused = focused
        }
    }

    // MARK: - Header & Live Search

    private var headerBar: some View {
        HStack(spacing: 10) {
            if showSearchBar {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                        .font(.system(size: 13, weight: .medium))

                    TextField("Search windows or apps…", text: $controller.searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13.5))
                        .focused($searchFieldFocused)
                        .onTapGesture {
                            controller.activateSearchMode()
                        }

                    if !controller.searchQuery.isEmpty {
                        Button {
                            controller.searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(
                            controller.isSearchFocused ? Color.accentColor.opacity(0.8) : Color.primary.opacity(0.08),
                            lineWidth: 1
                        )
                )
            } else {
                HStack(spacing: 6) {
                    Text(controller.activeProfile.name)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Button {
                        controller.activateSearchMode()
                    } label: {
                        Label("Search", systemImage: "magnifyingglass")
                            .font(.system(size: 11, weight: .medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }

            // Style quick-switcher (Thumbnails / App Icons / Titles — all unlocked!)
            HStack(spacing: 2) {
                styleButton(.thumbnails, icon: "square.grid.2x2", help: "Thumbnails (1)")
                styleButton(.appIcons, icon: "app.dashed", help: "App Icons (2)")
                styleButton(.titles, icon: "list.bullet", help: "Titles (3)")
            }
            .padding(2)
            .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
    }

    private func styleButton(_ style: SwitcherStyle, icon: String, help: String) -> some View {
        let isSelected = controller.activeStyle == style
        return Button {
            controller.switchStyle(style)
        } label: {
            Image(systemName: icon)
                .font(.system(size: 11.5, weight: .semibold))
                .frame(width: 26, height: 22)
                .background(
                    isSelected ? Color.accentColor.opacity(0.85) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 5, style: .continuous)
                )
                .foregroundStyle(isSelected ? Color.white : Color.secondary)
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: - Style 1: Thumbnails (with Pro Auto-Size)

    private var thumbnailsContent: some View {
        let maxW = controller.screenBounds.width * CGFloat(appearance.maxScreenWidthFraction) - 36
        let maxH = controller.screenBounds.height * CGFloat(appearance.maxScreenHeightFraction) - 130
        let grid = AutoSizeLayout.compute(
            windows: controller.displayedWindows.map(\.metadata),
            maxWidth: maxW,
            maxHeight: maxH,
            appearance: appearance
        )
        let byID = Dictionary(uniqueKeysWithValues: controller.displayedWindows.enumerated().map { ($0.element.id, ($0.offset, $0.element)) })

        return ScrollView([.vertical], showsIndicators: true) {
            VStack(spacing: 12) {
                ForEach(Array(grid.rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 12) {
                        ForEach(row, id: \.windowID) { tile in
                            if let pair = byID[tile.windowID] {
                                ThumbnailTileView(
                                    item: pair.1,
                                    index: pair.0,
                                    isSelected: pair.0 == controller.selectedIndex,
                                    width: tile.width,
                                    height: tile.height,
                                    appearance: appearance,
                                    hoverToSelect: settingsStore.settings.hoverToSelect,
                                    onHoverSelect: { controller.selectedIndex = pair.0 },
                                    onClick: { controller.selectWindow(at: pair.0, commit: true) },
                                    onClose: { controller.performQuickAction(.closeWindow, on: pair.0) },
                                    onMinimize: { controller.performQuickAction(.toggleMinimize, on: pair.0) }
                                )
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 2)
        }
    }

    // MARK: - Style 2: App Icons (macOS Command-Tab inspired)

    private var appIconsContent: some View {
        let iconSize = CGFloat(appearance.appIconSize)
        let countsByPID = Dictionary(grouping: controller.displayedWindows, by: { $0.metadata.ownerPID }).mapValues(\.count)
        let selectedItem = controller.displayedWindows.indices.contains(controller.selectedIndex)
            ? controller.displayedWindows[controller.selectedIndex]
            : nil

        return VStack(spacing: 12) {
            ScrollView(.vertical, showsIndicators: false) {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: iconSize + 28, maximum: iconSize + 44), spacing: 10)],
                    spacing: 12
                ) {
                    ForEach(Array(controller.displayedWindows.enumerated()), id: \.element.id) { idx, item in
                        let isSelected = idx == controller.selectedIndex
                        let count = countsByPID[item.metadata.ownerPID] ?? 1
                        VStack(spacing: 6) {
                            ZStack(alignment: .topTrailing) {
                                Image(nsImage: item.appIcon)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: iconSize, height: iconSize)
                                    .opacity(item.metadata.isHidden || item.metadata.isMinimized ? 0.55 : 1.0)

                                if appearance.showWindowCountOnIcons && count > 1 {
                                    Text("\(count)")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(Color.accentColor, in: Capsule())
                                        .offset(x: 4, y: -4)
                                }
                            }
                            Text(item.metadata.appName)
                                .font(.system(size: CGFloat(appearance.titleFontSize), weight: isSelected ? .semibold : .regular))
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .frame(maxWidth: iconSize + 26)
                        }
                        .padding(8)
                        .background(
                            isSelected ? Color.accentColor.opacity(0.28) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            controller.selectWindow(at: idx, commit: true)
                        }
                        .onHover { hovering in
                            if hovering && settingsStore.settings.hoverToSelect {
                                controller.selectedIndex = idx
                            }
                        }
                    }
                }
                .padding(.horizontal, 4)
            }

            if let selectedItem {
                HStack(spacing: 8) {
                    Image(nsImage: selectedItem.appIcon)
                        .resizable()
                        .frame(width: 16, height: 16)
                    Text(selectedItem.metadata.appName)
                        .font(.system(size: 12.5, weight: .semibold))
                    Text("—")
                        .foregroundStyle(.secondary)
                    Text(selectedItem.metadata.displayTitle)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.07), in: Capsule())
            }
        }
    }

    // MARK: - Style 3: Titles List (Pro Unlocked!)

    private var titlesContent: some View {
        let selectedItem = controller.displayedWindows.indices.contains(controller.selectedIndex)
            ? controller.displayedWindows[controller.selectedIndex]
            : nil

        return HStack(spacing: 12) {
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(spacing: 4) {
                        ForEach(Array(controller.displayedWindows.enumerated()), id: \.element.id) { idx, item in
                            TitleRowView(
                                item: item,
                                isSelected: idx == controller.selectedIndex,
                                appearance: appearance,
                                hoverToSelect: settingsStore.settings.hoverToSelect,
                                onHoverSelect: { controller.selectedIndex = idx },
                                onClick: { controller.selectWindow(at: idx, commit: true) },
                                onClose: { controller.performQuickAction(.closeWindow, on: idx) },
                                onMinimize: { controller.performQuickAction(.toggleMinimize, on: idx) }
                            )
                            .id(item.id)
                        }
                    }
                }
                .onChange(of: controller.selectedIndex) { _, newIdx in
                    if controller.displayedWindows.indices.contains(newIdx) {
                        withAnimation(.easeOut(duration: 0.1)) {
                            proxy.scrollTo(controller.displayedWindows[newIdx].id, anchor: .center)
                        }
                    }
                }
            }

            if let selectedItem, let thumb = selectedItem.thumbnail {
                VStack(spacing: 8) {
                    Image(nsImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
                    Text(selectedItem.metadata.displayTitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
                .frame(width: 210)
                .padding(8)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }

    // MARK: - Empty & Footer

    private var emptyStateView: some View {
        VStack(spacing: 8) {
            Image(systemName: controller.searchQuery.isEmpty ? "macwindow.on.rectangle" : "magnifyingglass")
                .font(.system(size: 28))
                .foregroundStyle(.secondary)
            Text(controller.searchQuery.isEmpty ? "No matching windows" : "No windows match \"\(controller.searchQuery)\"")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 110)
    }

    private var footerBar: some View {
        HStack(spacing: 12) {
            Text("\(controller.displayedWindows.count) window\(controller.displayedWindows.count == 1 ? "" : "s")")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)

            Spacer()

            HStack(spacing: 10) {
                keyHint("↩", "Switch")
                keyHint("/", "Search")
                keyHint("W", "Close")
                keyHint("M", "Min")
                keyHint("H", "Hide")
                keyHint("Q", "Quit")
                keyHint("1-3", "Style")
            }
        }
        .padding(.top, 2)
    }

    private func keyHint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 3) {
            Text(key)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(Color.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Thumbnail Tile

private struct ThumbnailTileView: View {
    let item: LiveWindowItem
    let index: Int
    let isSelected: Bool
    let width: CGFloat
    let height: CGFloat
    let appearance: AppearanceSettings
    let hoverToSelect: Bool
    let onHoverSelect: () -> Void
    let onClick: () -> Void
    let onClose: () -> Void
    let onMinimize: () -> Void

    @State private var isHovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Header with app icon, title, badges, hover actions
            HStack(spacing: 6) {
                if appearance.showAppBadges {
                    Image(nsImage: item.appIcon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 18, height: 18)
                }

                Text(item.metadata.displayTitle)
                    .font(.system(size: CGFloat(appearance.titleFontSize), weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 2)

                if appearance.showHoverActions && isHovering && item.axElement != nil {
                    HStack(spacing: 4) {
                        Button(action: onMinimize) {
                            Image(systemName: "minus.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.orange)
                        }
                        .buttonStyle(.plain)
                        .help("Minimize / Restore (M)")

                        Button(action: onClose) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                        .help("Close window (W)")
                    }
                } else if appearance.showStatusBadges {
                    statusBadge
                }
            }
            .frame(height: 20)

            // Thumbnail preview body
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.primary.opacity(0.07))

                if let thumb = item.thumbnail {
                    Image(nsImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .opacity(item.metadata.isMinimized || item.metadata.isHidden ? 0.65 : 1.0)
                } else {
                    VStack(spacing: 6) {
                        Image(nsImage: item.appIcon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 44, height: 44)
                        Text(item.metadata.appName)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .opacity(0.85)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(8)
        .frame(width: width, height: height)
        .background(
            isSelected
                ? Color.accentColor.opacity(0.26)
                : (isHovering ? Color.primary.opacity(0.08) : Color.primary.opacity(0.04)),
            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(
                    isSelected ? Color.accentColor : Color.primary.opacity(0.08),
                    lineWidth: isSelected ? 2 : 1
                )
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onClick)
        .onHover { hovering in
            isHovering = hovering
            if hovering && hoverToSelect {
                onHoverSelect()
            }
        }
    }

    @ViewBuilder
    private var statusBadge: some View {
        if item.metadata.isMinimized {
            pill("Min", color: .orange)
        } else if item.metadata.isHidden {
            pill("Hidden", color: .purple)
        } else if item.metadata.isFullscreen {
            pill("Full", color: .blue)
        } else if !item.metadata.isOnCurrentSpace {
            pill("Space", color: .gray)
        }
    }

    private func pill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(color.opacity(0.16), in: Capsule())
    }
}

// MARK: - Title List Row

private struct TitleRowView: View {
    let item: LiveWindowItem
    let isSelected: Bool
    let appearance: AppearanceSettings
    let hoverToSelect: Bool
    let onHoverSelect: () -> Void
    let onClick: () -> Void
    let onClose: () -> Void
    let onMinimize: () -> Void

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: item.appIcon)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 24, height: 24)
                .opacity(item.metadata.isHidden || item.metadata.isMinimized ? 0.6 : 1.0)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.metadata.displayTitle)
                    .font(.system(size: CGFloat(appearance.titleFontSize + 1), weight: isSelected ? .semibold : .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(item.metadata.appName)
                    .font(.system(size: CGFloat(max(appearance.titleFontSize - 1, 10))))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            if appearance.showStatusBadges {
                if item.metadata.isMinimized {
                    badge("Minimized", color: .orange)
                } else if item.metadata.isHidden {
                    badge("Hidden", color: .purple)
                } else if item.metadata.isFullscreen {
                    badge("Fullscreen", color: .blue)
                } else if !item.metadata.isOnCurrentSpace {
                    badge("Other Space", color: .secondary)
                }
            }

            if appearance.showHoverActions && isHovering && item.axElement != nil {
                HStack(spacing: 6) {
                    Button(action: onMinimize) {
                        Image(systemName: "minus.circle.fill")
                            .foregroundStyle(.orange)
                    }
                    .buttonStyle(.plain)

                    Button(action: onClose) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            isSelected
                ? Color.accentColor.opacity(0.28)
                : (isHovering ? Color.primary.opacity(0.07) : Color.clear),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(isSelected ? Color.accentColor.opacity(0.9) : Color.clear, lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onClick)
        .onHover { hovering in
            isHovering = hovering
            if hovering && hoverToSelect {
                onHoverSelect()
            }
        }
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.15), in: Capsule())
    }
}
