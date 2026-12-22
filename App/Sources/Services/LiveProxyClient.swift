import Foundation
import HintsCore

struct LiveProxyClient: ProxyClient {
    let baseURL: URL

    /// Nil until proxy/ is deployed and its address is in App/project.yml.
    static var configured: LiveProxyClient? {
        guard let text = Bundle.main.object(forInfoDictionaryKey: "HintsProxyURL") as? String,
              let url = URL(string: text), url.scheme == "https" else { return nil }
        return LiveProxyClient(baseURL: url)
    }

    func similarArtists(to artist: String) async throws -> [SimilarArtist] { try await get("similar", ["artist": artist]) }
    func artistInfo(_ artist: String) async throws -> ArtistInfo { try await get("artist", ["artist": artist]) }
    func topArtists(tag: String) async throws -> [String] { try await get("tag", ["tag": tag]) }
    func links(for appleMusicURL: URL) async throws -> ServiceLinks { try await get("links", ["url": appleMusicURL.absoluteString]) }
    func daily() async throws -> DailyRounds { try await get("daily", [:]) }

    private func get<Answer: Decodable>(_ path: String, _ query: [String: String]) async throws -> Answer {
        var url = baseURL.appending(path: "v1/\(path)")
        if !query.isEmpty { url.append(queryItems: query.map { URLQueryItem(name: $0.key, value: $0.value) }) }
        // Names like "Florence + The Machine": a plain "+" would arrive as a space.
        if var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
            url = parts.url ?? url
        }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("ios", forHTTPHeaderField: "X-Hints-Client")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Answer.self, from: data)
    }
}
