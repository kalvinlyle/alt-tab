import AppKit
import CoreGraphics
import ScreenCaptureKit
import MacAltTabCore

@MainActor
public final class ThumbnailCapturer {
    public static let shared = ThumbnailCapturer()

    private var cache: [UInt32: (image: NSImage, capturedAt: Date)] = [:]
    private let cacheTTL: TimeInterval = 4.0

    public init() {}

    public func cachedThumbnail(for windowID: UInt32) -> NSImage? {
        cache[windowID]?.image
    }

    /// Captures live window thumbnails asynchronously using ScreenCaptureKit (macOS 14+).
    /// Falls back cleanly without blocking when Screen Recording permission is not granted.
    public func captureThumbnails(
        for windowIDs: [UInt32],
        onUpdate: @escaping @MainActor (UInt32, NSImage) -> Void
    ) {
        guard CGPreflightScreenCaptureAccess() else { return }

        let now = Date()
        let idsToCapture = windowIDs.filter { id in
            if let cached = cache[id], now.timeIntervalSince(cached.capturedAt) < cacheTTL {
                return false
            }
            return true
        }
        guard !idsToCapture.isEmpty else { return }

        let requestedSet = Set(idsToCapture)

        Task.detached(priority: .userInitiated) {
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false)
                let matchingWindows = content.windows.filter { requestedSet.contains($0.windowID) }

                await withTaskGroup(of: (UInt32, CGImage?).self) { group in
                    for scWindow in matchingWindows {
                        let wid = scWindow.windowID
                        let frame = scWindow.frame
                        group.addTask {
                            let filter = SCContentFilter(desktopIndependentWindow: scWindow)
                            let config = SCStreamConfiguration()
                            let maxDim: CGFloat = 520
                            let width = max(frame.width, 100)
                            let height = max(frame.height, 80)
                            let scale = min(maxDim / max(width, height), 1.0)
                            config.width = max(Int((width * scale).rounded()), 80)
                            config.height = max(Int((height * scale).rounded()), 60)
                            config.showsCursor = false
                            config.scalesToFit = true
                            config.captureResolution = .nominal

                            do {
                                let cgImage = try await SCScreenshotManager.captureImage(
                                    contentFilter: filter,
                                    configuration: config
                                )
                                return (wid, cgImage)
                            } catch {
                                return (wid, nil)
                            }
                        }
                    }

                    for await (wid, cgImage) in group {
                        guard let cgImage else { continue }
                        await MainActor.run {
                            let nsImage = NSImage(
                                cgImage: cgImage,
                                size: NSSize(width: cgImage.width, height: cgImage.height)
                            )
                            self.cache[wid] = (nsImage, Date())
                            onUpdate(wid, nsImage)
                        }
                    }
                }
            } catch {
                DebugLogger.shared.log(
                    "Thumbnail capture skipped: \(error.localizedDescription)",
                    level: .debug,
                    category: "Thumbnails"
                )
            }
        }
    }

    public func pruneCache(keeping validIDs: Set<UInt32>) {
        cache = cache.filter { validIDs.contains($0.key) }
    }
}
