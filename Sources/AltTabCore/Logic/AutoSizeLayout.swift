import Foundation
import CoreGraphics

public struct ThumbnailTileLayout: Equatable, Sendable {
    public let windowID: UInt32
    public let width: CGFloat
    public let height: CGFloat

    public init(windowID: UInt32, width: CGFloat, height: CGFloat) {
        self.windowID = windowID
        self.width = width
        self.height = height
    }
}

public struct AutoSizeGridResult: Equatable, Sendable {
    public let rows: [[ThumbnailTileLayout]]
    public let contentWidth: CGFloat
    public let contentHeight: CGFloat
    public let rowHeight: CGFloat

    public init(
        rows: [[ThumbnailTileLayout]],
        contentWidth: CGFloat,
        contentHeight: CGFloat,
        rowHeight: CGFloat
    ) {
        self.rows = rows
        self.contentWidth = contentWidth
        self.contentHeight = contentHeight
        self.rowHeight = rowHeight
    }
}

/// Pro Auto-Sized Thumbnail layout engine.
/// Packs window thumbnails proportionally to their real aspect ratios into balanced rows
/// that automatically scale to fit cleanly inside the target screen bounds.
public enum AutoSizeLayout {
    public static func compute(
        windows: [WindowMetadata],
        maxWidth: CGFloat,
        maxHeight: CGFloat,
        appearance: AppearanceSettings,
        spacing: CGFloat = 12,
        tileHeaderHeight: CGFloat = 30
    ) -> AutoSizeGridResult {
        guard !windows.isEmpty else {
            return AutoSizeGridResult(rows: [], contentWidth: 360, contentHeight: 120, rowHeight: 120)
        }

        let safeMaxWidth = max(maxWidth, 320)
        let safeMaxHeight = max(maxHeight, 180)

        if !appearance.autoSizeThumbnails {
            return computeFixedGrid(
                windows: windows,
                maxWidth: safeMaxWidth,
                tileWidth: CGFloat(appearance.manualThumbnailWidth),
                tileHeight: CGFloat(appearance.manualThumbnailHeight),
                spacing: spacing
            )
        }

        // Auto-size: try candidate row heights from large to small and pick the largest one
        // that fits within `maxRows` and `safeMaxHeight` without horizontal overflow.
        let minThumbHeight: CGFloat = 92
        let maxThumbHeight: CGFloat = min(220, safeMaxHeight - tileHeaderHeight)
        let maxRowsAllowed = max(1, appearance.maxRows)

        var bestResult: AutoSizeGridResult?

        for step in stride(from: maxThumbHeight, through: minThumbHeight, by: -8) {
            let candidate = packRows(
                windows: windows,
                thumbnailHeight: step,
                tileHeaderHeight: tileHeaderHeight,
                maxWidth: safeMaxWidth,
                spacing: spacing
            )
            let fitsHeight = candidate.contentHeight <= safeMaxHeight
            let fitsRows = candidate.rows.count <= maxRowsAllowed
            bestResult = candidate
            if fitsHeight && fitsRows {
                return candidate
            }
        }

        return bestResult ?? packRows(
            windows: windows,
            thumbnailHeight: minThumbHeight,
            tileHeaderHeight: tileHeaderHeight,
            maxWidth: safeMaxWidth,
            spacing: spacing
        )
    }

    private static func packRows(
        windows: [WindowMetadata],
        thumbnailHeight: CGFloat,
        tileHeaderHeight: CGFloat,
        maxWidth: CGFloat,
        spacing: CGFloat
    ) -> AutoSizeGridResult {
        let tileHeight = thumbnailHeight + tileHeaderHeight
        let minTileWidth: CGFloat = 136
        let maxTileWidth: CGFloat = min(maxWidth, max(280, thumbnailHeight * 2.15))

        var rows: [[ThumbnailTileLayout]] = []
        var currentRow: [ThumbnailTileLayout] = []
        var currentRowWidth: CGFloat = 0

        for win in windows {
            let rawWidth = thumbnailHeight * win.aspectRatio + 12
            let tileWidth = min(max(rawWidth, minTileWidth), maxTileWidth).rounded()
            let needed = currentRow.isEmpty ? tileWidth : (currentRowWidth + spacing + tileWidth)

            if !currentRow.isEmpty && needed > maxWidth {
                rows.append(currentRow)
                currentRow = [ThumbnailTileLayout(windowID: win.id, width: tileWidth, height: tileHeight)]
                currentRowWidth = tileWidth
            } else {
                currentRow.append(ThumbnailTileLayout(windowID: win.id, width: tileWidth, height: tileHeight))
                currentRowWidth = needed
            }
        }

        if !currentRow.isEmpty {
            rows.append(currentRow)
        }

        let widestRow = rows.map { row in
            row.reduce(CGFloat(0)) { $0 + $1.width } + CGFloat(max(0, row.count - 1)) * spacing
        }.max() ?? minTileWidth

        let totalHeight = CGFloat(rows.count) * tileHeight + CGFloat(max(0, rows.count - 1)) * spacing

        return AutoSizeGridResult(
            rows: rows,
            contentWidth: min(widestRow, maxWidth),
            contentHeight: totalHeight,
            rowHeight: tileHeight
        )
    }

    private static func computeFixedGrid(
        windows: [WindowMetadata],
        maxWidth: CGFloat,
        tileWidth: CGFloat,
        tileHeight: CGFloat,
        spacing: CGFloat
    ) -> AutoSizeGridResult {
        let safeTileWidth = min(max(tileWidth, 120), maxWidth)
        let safeTileHeight = max(tileHeight, 90)
        let perRow = max(1, Int((maxWidth + spacing) / (safeTileWidth + spacing)))

        var rows: [[ThumbnailTileLayout]] = []
        var index = 0
        while index < windows.count {
            let end = min(index + perRow, windows.count)
            let slice = windows[index..<end].map {
                ThumbnailTileLayout(windowID: $0.id, width: safeTileWidth, height: safeTileHeight)
            }
            rows.append(slice)
            index = end
        }

        let maxCols = rows.map(\.count).max() ?? 1
        let contentWidth = CGFloat(maxCols) * safeTileWidth + CGFloat(max(0, maxCols - 1)) * spacing
        let contentHeight = CGFloat(rows.count) * safeTileHeight + CGFloat(max(0, rows.count - 1)) * spacing

        return AutoSizeGridResult(
            rows: rows,
            contentWidth: contentWidth,
            contentHeight: contentHeight,
            rowHeight: safeTileHeight
        )
    }
}
