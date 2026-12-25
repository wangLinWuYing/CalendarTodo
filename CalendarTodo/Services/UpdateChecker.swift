import Foundation

enum UpdateCheckState: Equatable {
    case idle
    case checking
    case upToDate(current: String)
    case available(version: String, url: URL)
    case failed(String)
}

final class UpdateChecker: ObservableObject {
    @Published var state: UpdateCheckState = .idle

    private let repo: String
    private let currentVersionProvider: () -> String

    init(
        repo: String = "wangLinWuYing/CalendarTodo",
        currentVersionProvider: @escaping () -> String = {
            Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.0.0"
        }
    ) {
        self.repo = repo
        self.currentVersionProvider = currentVersionProvider
    }

    var currentVersion: String {
        currentVersionProvider()
    }

    func checkForUpdates() {
        guard let url = URL(string: "https://api.github.com/repos/\(repo)/releases/latest") else { return }
        state = .checking

        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 10

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let error {
                    self.state = .failed(error.localizedDescription)
                    return
                }
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                      let data,
                      let payload = try? JSONDecoder().decode(GitHubReleasePayload.self, from: data) else {
                    self.state = .failed("无法获取最新版本信息")
                    return
                }
                let remote = payload.tagName.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
                let current = self.currentVersion
                if Self.isVersion(remote, newerThan: current), let releaseURL = URL(string: payload.htmlURL) {
                    self.state = .available(version: remote, url: releaseURL)
                } else {
                    self.state = .upToDate(current: current)
                }
            }
        }.resume()
    }

    static func isVersion(_ remote: String, newerThan current: String) -> Bool {
        let r = parseParts(remote)
        let c = parseParts(current)
        let count = max(r.count, c.count)
        for i in 0..<count {
            let rv = i < r.count ? r[i] : 0
            let cv = i < c.count ? c[i] : 0
            if rv != cv { return rv > cv }
        }
        return false
    }

    private static func parseParts(_ version: String) -> [Int] {
        version
            .trimmingCharacters(in: CharacterSet(charactersIn: "vV "))
            .split(separator: ".")
            .map { Int($0.prefix { $0.isNumber }) ?? 0 }
    }

    private struct GitHubReleasePayload: Decodable {
        let tagName: String
        let htmlURL: String

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlURL = "html_url"
        }
    }
}
