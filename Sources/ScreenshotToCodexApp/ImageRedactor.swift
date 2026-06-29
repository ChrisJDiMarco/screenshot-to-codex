import AppKit
import Foundation
import ScreenshotToCodexCore

enum ImageRedactor {
    static func redactedCopy(of url: URL, redactions: [NormalizedRedaction]) throws -> URL {
        guard !redactions.isEmpty else { return url }
        guard let image = NSImage(contentsOf: url) else { return url }

        let output = NSImage(size: image.size)
        output.lockFocus()
        image.draw(in: NSRect(origin: .zero, size: image.size))
        NSColor.black.withAlphaComponent(0.88).setFill()
        for redaction in redactions {
            let rect = NSRect(
                x: redaction.x * image.size.width,
                y: (1 - redaction.y - redaction.height) * image.size.height,
                width: redaction.width * image.size.width,
                height: redaction.height * image.size.height
            )
            NSBezierPath(roundedRect: rect, xRadius: 8, yRadius: 8).fill()
        }
        output.unlockFocus()

        guard let tiff = output.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            return url
        }

        let redactedURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("screenshot-to-codex-redacted-\(UUID().uuidString).png")
        try png.write(to: redactedURL)
        return redactedURL
    }
}
