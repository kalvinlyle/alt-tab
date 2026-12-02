#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="MacAltTab"
BUNDLE_ID="com.local.macalttab"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "Building $APP_NAME (release)..."
cd "$ROOT_DIR"
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/$APP_NAME"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "Error: compiled binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

# Generate native macOS .icns icon using Swift + iconutil
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"

swift - "$ICONSET_DIR" <<'SWIFT'
import AppKit
import Foundation

let outDir = CommandLine.arguments[1]
let sizes: [(String, CGFloat)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in sizes {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(px),
        pixelsHigh: Int(px),
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let rect = NSRect(x: 0, y: 0, width: px, height: px)
    let inset = rect.insetBy(dx: px * 0.06, dy: px * 0.06)
    let bgPath = NSBezierPath(roundedRect: inset, xRadius: px * 0.22, yRadius: px * 0.22)

    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.14, green: 0.45, blue: 0.98, alpha: 1.0),
        NSColor(calibratedRed: 0.42, green: 0.24, blue: 0.92, alpha: 1.0)
    ])
    gradient?.draw(in: bgPath, angle: -45)

    NSColor.white.withAlphaComponent(0.22).setStroke()
    bgPath.lineWidth = max(1, px * 0.015)
    bgPath.stroke()

    let backRect = NSRect(x: px * 0.18, y: px * 0.36, width: px * 0.46, height: px * 0.38)
    let backCard = NSBezierPath(roundedRect: backRect, xRadius: px * 0.06, yRadius: px * 0.06)
    NSColor.white.withAlphaComponent(0.32).setFill()
    backCard.fill()

    let frontRect = NSRect(x: px * 0.36, y: px * 0.22, width: px * 0.48, height: px * 0.40)
    let frontCard = NSBezierPath(roundedRect: frontRect, xRadius: px * 0.06, yRadius: px * 0.06)
    NSColor.white.withAlphaComponent(0.95).setFill()
    frontCard.fill()

    if px >= 64 {
        let dotColors: [NSColor] = [
            NSColor(calibratedRed: 1.0, green: 0.37, blue: 0.34, alpha: 1.0),
            NSColor(calibratedRed: 1.0, green: 0.74, blue: 0.18, alpha: 1.0),
            NSColor(calibratedRed: 0.15, green: 0.79, blue: 0.25, alpha: 1.0)
        ]
        let dotSize = px * 0.036
        for (idx, color) in dotColors.enumerated() {
            color.setFill()
            let dotRect = NSRect(
                x: frontRect.minX + px * 0.045 + CGFloat(idx) * (dotSize * 1.55),
                y: frontRect.maxY - px * 0.075,
                width: dotSize,
                height: dotSize
            )
            NSBezierPath(ovalIn: dotRect).fill()
        }

        let symbol = "⌘⇥" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: px * 0.145, weight: .bold),
            .foregroundColor: NSColor(calibratedRed: 0.22, green: 0.33, blue: 0.88, alpha: 1.0)
        ]
        let textSize = symbol.size(withAttributes: attrs)
        symbol.draw(
            at: NSPoint(
                x: frontRect.midX - textSize.width / 2,
                y: frontRect.minY + (frontRect.height - px * 0.09 - textSize.height) / 2
            ),
            withAttributes: attrs
        )
    }

    NSGraphicsContext.restoreGraphicsState()
    let data = rep.representation(using: .png, properties: [:])!
    try! data.write(to: URL(fileURLWithPath: "\(outDir)/\(filename)"))
}
SWIFT

iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR"

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSAccessibilityUsageDescription</key>
    <string>MacAltTab requires Accessibility permission to intercept Command+Tab / Option+Tab shortcuts and switch, minimize, or close windows.</string>
    <key>NSScreenCaptureUsageDescription</key>
    <string>MacAltTab uses Screen Recording permission locally to render live window thumbnails in the switcher overlay.</string>
</dict>
</plist>
EOF

echo "Ad-hoc signing $APP_BUNDLE..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Built successfully: $APP_BUNDLE"
