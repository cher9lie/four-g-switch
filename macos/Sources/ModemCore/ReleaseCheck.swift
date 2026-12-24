import Foundation

public enum ReleaseCheck {
    struct Release: Decodable {
        struct Asset: Decodable { let name: String }
        let tag_name: String
        let draft, prerelease: Bool
        let assets: [Asset]
    }

    // Stable versions sort above numbered betas with the same core.
    static func rank(_ version: String) -> [Int]? {
        let parts = version.components(separatedBy: "-beta.")
        guard parts.count <= 2 else { return nil }
        var fields = parts[0].components(separatedBy: ".")
        guard fields.count == 3 else { return nil }
        if parts.count == 2 { fields.append(parts[1]) }
        guard fields.allSatisfy({ (1...8).contains($0.utf8.count) && $0.utf8.allSatisfy { (48...57).contains($0) } }) else { return nil }
        return fields.compactMap { Int($0) } + (parts.count == 1 ? [Int.max] : [])
    }
    public static func newer(_ tag: String, than current: String) -> Bool {
        guard tag.first == "v", let next = rank(String(tag.dropFirst())), let installed = rank(current),
              current.contains("-beta.") || !tag.contains("-beta.") else { return false }
        return installed.lexicographicallyPrecedes(next)
    }
    public static func select(_ data: Data, current: String, arch: String) throws -> String? {
        let releases = try JSONDecoder().decode([Release].self, from: data)
        var best = current
        for release in releases where !release.draft {
            if release.prerelease && !current.contains("-beta.") { continue }
            let tag = release.tag_name
            guard newer(tag, than: current), let next = rank(String(tag.dropFirst())),
                  let previous = rank(best), previous.lexicographicallyPrecedes(next) else { continue }
            let version = String(tag.dropFirst())
            if release.assets.contains(where: { $0.name == "FourGSwitch-\(version)-macos-\(arch).dmg" }) {
                best = version
            }
        }
        return best == current ? nil : "v" + best
    }
}
