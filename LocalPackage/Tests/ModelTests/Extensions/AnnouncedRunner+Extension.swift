import CoreGraphics

@testable import DataSource

extension AnnouncedRunner {
    static func dummy(id: String = "sushi", previewFrames: [PreviewFrame] = []) -> AnnouncedRunner {
        AnnouncedRunner(
            id: id,
            displayName: id,
            author: "Tester",
            isTemplate: false,
            previewFrames: previewFrames
        )
    }
}

extension PreviewFrame {
    static func dummy(width: Int, duration: Double = 0.02) -> PreviewFrame {
        let context = CGContext(
            data: nil,
            width: width,
            height: 36,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return PreviewFrame(cgImage: context.makeImage()!, duration: duration)
    }
}
