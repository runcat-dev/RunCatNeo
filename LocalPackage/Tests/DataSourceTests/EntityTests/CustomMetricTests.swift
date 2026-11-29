import Foundation
import Testing

@testable import DataSource

struct CustomMetricTests {
    @Test
    func decode_with_normalizedValue_yields_value() throws {
        let json = """
            { "title": "Context", "formattedValue": "5.4%", "normalizedValue": 0.054 }
            """.data(using: .utf8)!
        let metric = try JSONDecoder().decode(CustomMetric.self, from: json)
        #expect(metric == CustomMetric(title: "Context", formattedValue: "5.4%", normalized: .value(0.054)))
    }

    @Test
    func decode_with_normalizedValues_yields_values() throws {
        let json = """
            { "title": "GPU", "formattedValue": "42%", "normalizedValues": [0.31, 0.35, 0.42] }
            """.data(using: .utf8)!
        let metric = try JSONDecoder().decode(CustomMetric.self, from: json)
        #expect(metric == CustomMetric(title: "GPU", formattedValue: "42%", normalized: .values([0.31, 0.35, 0.42])))
    }

    @Test
    func decode_with_empty_normalizedValues_yields_empty_values() throws {
        let json = """
            { "title": "GPU", "formattedValue": "0%", "normalizedValues": [] }
            """.data(using: .utf8)!
        let metric = try JSONDecoder().decode(CustomMetric.self, from: json)
        #expect(metric == CustomMetric(title: "GPU", formattedValue: "0%", normalized: .values([])))
    }

    @Test
    func decode_without_normalized_keys_yields_nil() throws {
        let json = """
            { "title": "Model", "formattedValue": "Opus" }
            """.data(using: .utf8)!
        let metric = try JSONDecoder().decode(CustomMetric.self, from: json)
        #expect(metric == CustomMetric(title: "Model", formattedValue: "Opus"))
    }

    @Test
    func decode_throws_when_both_normalizedValue_and_normalizedValues_present() {
        let json = """
            { "title": "GPU", "formattedValue": "42%", "normalizedValue": 0.42, "normalizedValues": [0.31, 0.42] }
            """.data(using: .utf8)!
        #expect(throws: DecodingError.self) {
            _ = try JSONDecoder().decode(CustomMetric.self, from: json)
        }
    }

    @Test
    func decode_throws_when_normalizedValues_contains_null() {
        let json = """
            { "title": "GPU", "formattedValue": "42%", "normalizedValues": [0.31, null, 0.42] }
            """.data(using: .utf8)!
        #expect(throws: DecodingError.self) {
            _ = try JSONDecoder().decode(CustomMetric.self, from: json)
        }
    }

    @Test(arguments: [
        "https://example.com/path?query=value#fragment",
        "HTTPS://example.com",
    ])
    func decode_with_https_url_yields_url(urlString: String) throws {
        let json = """
            { "title": "Source", "formattedValue": "Example", "url": "\(urlString)" }
            """.data(using: .utf8)!
        let metric = try JSONDecoder().decode(CustomMetric.self, from: json)
        #expect(metric == CustomMetric(title: "Source", formattedValue: "Example", url: URL(string: urlString)))
    }

    @Test(arguments: [
        "",
        "example.com",
        "https://",
        "https:///path",
        "http://example.com",
        "file:///Applications",
        "shortcuts://run-shortcut?name=Example",
        "javascript:alert(1)",
    ])
    func decode_with_unsupported_url_yields_nil_url(urlString: String) throws {
        let json = """
            { "title": "Source", "formattedValue": "Example", "url": "\(urlString)" }
            """.data(using: .utf8)!
        let metric = try JSONDecoder().decode(CustomMetric.self, from: json)
        #expect(metric == CustomMetric(title: "Source", formattedValue: "Example"))
    }

    @Test
    func decode_with_null_url_yields_nil_url() throws {
        let json = """
            { "title": "Source", "formattedValue": "Example", "url": null }
            """.data(using: .utf8)!
        let metric = try JSONDecoder().decode(CustomMetric.self, from: json)
        #expect(metric == CustomMetric(title: "Source", formattedValue: "Example"))
    }

    @Test
    func decode_with_url_and_normalizedValue_yields_both() throws {
        let json = """
            { "title": "Build", "formattedValue": "50%", "url": "https://example.com", "normalizedValue": 0.5 }
            """.data(using: .utf8)!
        let metric = try JSONDecoder().decode(CustomMetric.self, from: json)
        #expect(metric == CustomMetric(
            title: "Build",
            formattedValue: "50%",
            url: URL(string: "https://example.com"),
            normalized: .value(0.5)
        ))
    }

    @Test
    func decode_throws_when_url_is_not_string() {
        let json = """
            { "title": "Source", "formattedValue": "Example", "url": 123 }
            """.data(using: .utf8)!
        #expect(throws: DecodingError.self) {
            _ = try JSONDecoder().decode(CustomMetric.self, from: json)
        }
    }
}
