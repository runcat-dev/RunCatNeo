import Foundation
import Testing

@testable import DataSource
@testable import Model

struct GalleryRunnerExtensionTests {
    @Test(arguments: [-0.04, 0, 0.04])
    func frameImage_returns_nearest_frame_and_loops(timeOffset: Double) {
        let frameImages = (0 ..< 3).map { _ in FrameImage.dummy() }
        let sut = GalleryRunner.dummy(frameImages: frameImages)
        for frameNumber in 2_400_000_000 ..< 2_400_000_300 {
            let time = Double(frameNumber) * GalleryRunner.frameInterval + timeOffset
            #expect(sut.frameImage(at: Date(timeIntervalSinceReferenceDate: time)) == frameImages[frameNumber % 3])
        }
    }

    @Test
    func frameImage_returns_nil_without_frames() {
        #expect(GalleryRunner.dummy().frameImage(at: Date.now) == nil)
    }
}
