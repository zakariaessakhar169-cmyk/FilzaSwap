import Foundation
import Darwin

/// Runtime privilege tier.
///
/// - sandbox:   stock signing, app container only (hotd0g not yet verified).
/// - hotdog:    stock signing + hotd0g sandbox escape verified: app/data/
///              group containers and Media reachable on iOS 15-18. Not root,
///              not a jailbreak; `/var` itself and root paths stay refused.
/// - trollstore: unsandboxed entitlements present.
/// - rooted:    effective uid 0 (jailbreak).
enum PrivilegeTier: String, CaseIterable, Identifiable {
    case sandbox, hotdog, trollstore, rooted
    var id: RawValue { rawValue }
    var label: String {
        switch self {
        case .sandbox: return "Stock sandbox"
        case .hotdog: return "hotd0g (containers, iOS 15–18)"
        case .trollstore: return "TrollStore (unsandboxed)"
        case .rooted: return "Rooted (jailbreak)"
        }
    }
    var shortLabel: String {
        switch self {
        case .sandbox: return "Sandbox"
        case .hotdog: return "hotd0g"
        case .trollstore: return "TrollStore"
        case .rooted: return "Root"
        }
    }
}

final class PrivilegeManager: ObservableObject {
    static let shared = PrivilegeManager()

    @Published private(set) var tier: PrivilegeTier
    @Published private(set) var rootReadable: Bool
    let euid: Int32

    private init() {
        euid = Int32(geteuid())
        let appContainers = "/private/var/mobile/Containers/Data/Application"
        let readable = (try? FileManager.default.contentsOfDirectory(atPath: appContainers)) != nil
        rootReadable = readable
        if euid == 0 { tier = .rooted }
        else if readable { tier = .trollstore }
        else { tier = .sandbox }
    }

    /// App/data/group containers reachable (hotd0g, TrollStore or jailbreak).
    var containerAccess: Bool { tier != .sandbox }
    /// Back-compat name used across the UI.
    var broadAccess: Bool { containerAccess }
    /// Truly unsandboxed: whole filesystem incl. `/` (TrollStore/jailbreak).
    var unsandboxedAccess: Bool { tier == .trollstore || tier == .rooted }
    var fullyRooted: Bool { tier == .rooted }

    func markHotdogActive() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.tier == .sandbox else { return }
            self.tier = .hotdog
            self.rootReadable = true
        }
    }

    var rootHelperAvailable: Bool {
        if Bundle.main.url(forResource: "privhelper", withExtension: nil) != nil { return true }
        return FileManager.default.fileExists(atPath: "/usr/local/bin/filedeck-helper")
    }

    func canRead(path: String) -> Bool {
        FileManager.default.isReadableFile(atPath: HotdogAccessManager.canonical(path))
    }

    var limitationNote: String {
        switch tier {
        case .rooted:
            return "Full root access active."
        case .trollstore:
            return "Unsandboxed build. Persistent root operations (chown, .deb install, real uicache, system cleanup) require a jailbreak; on iOS 17.6+/18.0 root spawning for non-root processes is blocked."
        case .hotdog:
            return "hotd0g active: app data/group containers and Media are reachable. This is not root — /var itself, most of Library and root-owned system paths stay refused, and chown/.deb/uicache still need a jailbreak."
        case .sandbox:
            return "Stock sandbox for now. Open Settings → hotd0g access: on iOS 18 pick a carrier folder once, then Test access. Signing must keep application-identifier = TEAMID.<bundle ID>."
        }
    }
}
