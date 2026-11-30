import Foundation
import Testing

@testable import DataSource
@testable import Model

struct GalleryRunnerExtensionTests {
    @Test
    func frameImage_advances_one_frame_per_interval_and_loops() {
        let frameImages = (0 ..< 3).map { _ in FrameImage.dummy() }
        let sut = GalleryRunner.dummy(frameImages: frameImages)
        for frameNumber in 2_400_000_000 ..< 2_400_000_300 {
            let date = Date(timeIntervalSinceReferenceDate: Double(frameNumber) * GalleryRunner.frameInterval)
            #expect(sut.frameImage(at: date) == frameImages[frameNumber % 3])
        }
    }

    @Test
    func frameImage_returns_nil_without_frames() {
        #expect(GalleryRunner.dummy().frameImage(at: Date.now) == nil)
    }
}
