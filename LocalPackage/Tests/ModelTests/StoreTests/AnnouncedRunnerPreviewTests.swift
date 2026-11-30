import Testing

@testable import DataSource
@testable import Model

struct AnnouncedRunnerPreviewTests {
    @MainActor @Test
    func init_shows_first_frame() {
        let frames = [PreviewFrame.dummy(width: 10), .dummy(width: 20)]
        #expect(AnnouncedRunnerPreview(runner: .dummy(previewFrames: frames)).currentFrame == frames[0])
    }

    @MainActor @Test
    func send_viewAppeared_loops_frames_until_viewDisappeared() async {
        let frames = [PreviewFrame.dummy(width: 10), .dummy(width: 20)]
        let sut = AnnouncedRunnerPreview(runner: .dummy(previewFrames: frames))
        await sut.send(.viewAppeared)
        #expect(await waitUntil { sut.currentFrame == frames[1] })
        #expect(await waitUntil { sut.currentFrame == frames[0] })
        await sut.send(.viewDisappeared)
        let stoppedFrame = sut.currentFrame
        #expect(await !changes(sut, from: stoppedFrame))
    }

    @MainActor @Test
    func send_viewAppeared_keeps_empty_state_without_frames() async {
        let sut = AnnouncedRunnerPreview(runner: .dummy())
        await sut.send(.viewAppeared)
        #expect(sut.currentFrame == nil)
    }

    @MainActor
    private func changes(_ sut: AnnouncedRunnerPreview, from frame: PreviewFrame?) async -> Bool {
        for _ in 0 ..< 10 {
            try? await Task.sleep(for: .milliseconds(10))
            if sut.currentFrame != frame { return true }
        }
        return false
    }
}
