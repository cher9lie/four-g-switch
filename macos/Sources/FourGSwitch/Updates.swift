import SwiftUI
import ModemCore

@MainActor final class Updates: ObservableObject {
    @Published var automatic = !UserDefaults.standard.bool(forKey: "disableUpdateChecks") {
        didSet {
            UserDefaults.standard.set(!automatic, forKey: "disableUpdateChecks")
            if automatic { Task { await check() } }
        }
    }
    @Published private(set) var latest: String?
    @Published private(set) var message: String?
    @Published private(set) var checking = false
    private var timer: Timer?
    private let repo = "cher9lie/four-g-switch"
    func start() {
        guard timer == nil else { return }
        let defaults = UserDefaults.standard
        if let tag = defaults.string(forKey: "availableRelease"), ReleaseCheck.newer(tag, than: AppVersion.current) {
            latest = tag
        }
        timer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.check() }
        }
        Task { await check() }
    }
    func check(manual: Bool = false) async {
        guard !checking, manual || automatic else { return }
        let defaults = UserDefaults.standard
        if !manual, let last = defaults.object(forKey: "releaseCheckedAt") as? Date,
           (0..<86400).contains(Date().timeIntervalSince(last)) { return }
        checking = true
        message = nil
        defer { checking = false }
        do {
            var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(repo)/releases?per_page=30")!,
                                     cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
            request.setValue("FourGSwitch/\(AppVersion.current)", forHTTPHeaderField: "User-Agent")
            let (data,response) = try await URLSession.shared.data(for: request)
            guard manual || automatic else { return }
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            #if arch(arm64)
            let arch = "arm64"
            #else
            let arch = "x86_64"
            #endif
            latest = try ReleaseCheck.select(data, current: AppVersion.current, arch: arch)
            defaults.set(latest, forKey: "availableRelease")
            defaults.set(Date(), forKey: "releaseCheckedAt")
            if manual && latest == nil { message = "已是最新版本 · " + AppVersion.current }
        } catch {
            if manual { message = "检查更新失败，请稍后重试" }
        }
    }
    var download: URL? {
        guard let latest, ReleaseCheck.newer(latest, than: AppVersion.current) else { return nil }
        return URL(string: "https://github.com/\(repo)/releases/tag/\(latest)")
    }
}
