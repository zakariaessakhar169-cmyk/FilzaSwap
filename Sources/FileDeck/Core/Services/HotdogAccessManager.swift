import Foundation

/// Owns hotd0g sandbox-extension grants for the process lifetime.
///
/// hotd0g (vendored from WQ Files, GPL-3.0-or-later) is a sandbox escape, not
/// root and not a jailbreak: it can grant `/private/var/mobile`,
/// `.../Containers`, `.../Media` and parts of `.../Library` on iOS 15-18.
/// `/var` itself, most of `Library` on iOS 15-18, and root-owned system paths
/// stay refused — that is expected and reported, never faked.
///
/// Grants are cached per canonical path (an ancestor grant covers children),
/// bounded, and released with `sandbox_extension_release` on eviction/reset.
/// Token requests can block on XPC for seconds, so callers that can should
/// run off the main thread (AppListService does).
final class HotdogAccessManager: ObservableObject {
    static let shared = HotdogAccessManager()

    enum CarrierState: String {
        case missing, unchecked, ready, notNeeded
        var label: String {
            switch self {
            case .missing: return "Missing — pick a folder below"
            case .unchecked: return "Not checked yet"
            case .ready: return "Ready"
            case .notNeeded: return "Not needed on iOS 15–17"
            }
        }
    }

    @Published private(set) var status: String = "Not probed yet"
    @Published private(set) var carrierState: CarrierState = .unchecked
    @Published private(set) var lastGrantOK: Bool?
    @Published private(set) var probing = false

    private let lock = NSLock()
    private var handles: [String: Int64] = [:]
    private var order: [String] = []
    private let maxGrants = 96

    private init() { refreshCarrierState() }

    // MARK: Paths

    static func canonical(_ path: String) -> String {
        if path == "/var" { return "/private/var" }
        if path.hasPrefix("/var/") { return "/private" + path }
        return path
    }
    static func canonicalURL(_ url: URL) -> URL {
        URL(fileURLWithPath: canonical(url.path))
    }

    func supports(_ path: String) -> Bool {
        wq_hotdog_supports(Self.canonical(path))
    }

    var needsCarrier: Bool {
        !wq_hotdog_plain_bookmark_available() && carrierState != .ready
    }

    func refreshCarrierState() {
        if wq_hotdog_plain_bookmark_available() {
            carrierState = .notNeeded
        } else {
            switch wq_hotdog_carrier_state() {
            case .ready: carrierState = .ready
            case .unchecked: carrierState = .unchecked
            default: carrierState = .missing
            }
        }
        status = wq_hotdog_status()
    }

    /// Save the FileProvider carrier picked by the user (iOS 18+).
    /// The folder itself is never read; only its bookmark is kept by hotd0g.
    @discardableResult
    func setCarrier(url: URL) -> Bool {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let ok = wq_hotdog_set_carrier_url(url)
        refreshCarrierState()
        if ok { status = "Carrier saved. Test access to verify." }
        return ok
    }

    // MARK: Grants

    /// Ensure a grant covering `path` (or an ancestor) is held.
    /// Returns true when the path is reachable through hotd0g or already
    /// readable without it. Never throws; failure detail is in `status`.
    @discardableResult
    func grant(path rawPath: String) -> Bool {
        let path = Self.canonical(rawPath)
        guard wq_hotdog_supports(path) else { return false }
        lock.lock()
        if handles.keys.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) {
            lock.unlock(); return true
        }
        lock.unlock()

        // Already readable (TrollStore/jailbreak/own container): no token needed.
        if (try? FileManager.default.contentsOfDirectory(atPath: path)) != nil {
            return true
        }

        let handle = wq_hotdog_token(path)
        let ok = handle >= 0
        DispatchQueue.main.async { [weak self] in
            self?.lastGrantOK = ok
            self?.status = wq_hotdog_status()
            self?.refreshCarrierState()
        }
        guard ok else { return false }

        lock.lock()
        if handles[path] == nil {
            handles[path] = handle
            order.append(path)
            while order.count > maxGrants {
                let victim = order.removeFirst()
                if let h = handles.removeValue(forKey: victim) {
                    _ = fd_sandbox_extension_release(h)
                }
            }
        } else {
            _ = fd_sandbox_extension_release(handle) // duplicate race; keep first
        }
        lock.unlock()
        return true
    }

    @discardableResult
    func grant(url: URL) -> Bool { grant(path: url.path) }

    /// Grant `path` and its parent (mutations need the parent directory).
    func grantForMutation(path: String) {
        _ = grant(path: (Self.canonical(path) as NSString).deletingLastPathComponent)
        _ = grant(path: path)
    }
    func grantForMutation(url: URL) { grantForMutation(path: url.path) }

    /// Directory names through hotd0g (grants the folder first).
    func listDirectory(path: String) -> [String]? {
        let canonical = Self.canonical(path)
        if let names = wq_hotdog_list_dir(canonical) { return names }
        _ = grant(path: canonical)
        return try? FileManager.default.contentsOfDirectory(atPath: canonical)
    }

    func reset() {
        lock.lock()
        for (_, h) in handles { _ = fd_sandbox_extension_release(h) }
        handles.removeAll(); order.removeAll()
        lock.unlock()
        wq_hotdog_reset()
        DispatchQueue.main.async { [weak self] in
            self?.lastGrantOK = nil
            self?.refreshCarrierState()
        }
    }

    /// User-facing probe: can we list app data containers right now?
    func probeContainers(completion: @escaping (Bool, String) -> Void) {
        probing = true
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let root = "/private/var/mobile/Containers/Data/Application"
            let names = self.listDirectory(path: root)
            let ok = names != nil
            let detail = ok
                ? "hotd0g OK — \(names?.count ?? 0) app data containers visible."
                : "hotd0g refused: \(wq_hotdog_status())"
            DispatchQueue.main.async {
                self.probing = false
                self.lastGrantOK = ok
                self.status = detail
                self.refreshCarrierState()
                if ok { PrivilegeManager.shared.markHotdogActive() }
                completion(ok, detail)
            }
        }
    }

    var logText: String { wq_log_text() }
    var identityProblem: String? { wq_hotdog_identity_problem() }
}
