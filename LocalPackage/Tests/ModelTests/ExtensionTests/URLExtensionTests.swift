import Foundation
import Testing

@testable import Model

struct URLExtensionTests {
    @Test
    func runnerGallery_appends_language_code_as_lang_query() {
        #expect(
            URL.runnerGallery(languageCode: "zh-Hans").absoluteString
                == "https://runcat-dev.github.io/RunnerGallery/?lang=zh-Hans"
        )
    }

    @Test
    func runnerGallery_omits_lang_query_without_language_code() {
        #expect(
            URL.runnerGallery(languageCode: nil).absoluteString
                == "https://runcat-dev.github.io/RunnerGallery/"
        )
    }

    @Test
    func runnerGallery_resource_urls_point_to_published_files() {
        #expect(
            [
                URL.runnerGalleryManifest,
                URL.runnerGalleryMetadata(id: "sushi"),
                URL.runnerGalleryPreview(id: "sushi"),
            ].map(\.absoluteString) == [
                "https://runcat-dev.github.io/RunnerGallery/runners/manifest.json",
                "https://runcat-dev.github.io/RunnerGallery/runners/sushi/metadata.json",
                "https://runcat-dev.github.io/RunnerGallery/runners/sushi/preview.png",
            ]
        )
    }
}
