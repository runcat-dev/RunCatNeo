@testable import DataSource

extension GalleryRunner {
    static func dummy(id: String = "sushi", frameImages: [FrameImage] = []) -> GalleryRunner {
        GalleryRunner(
            id: id,
            displayName: id,
            author: "Tester",
            isTemplate: false,
            frameImages: frameImages
        )
    }
}
