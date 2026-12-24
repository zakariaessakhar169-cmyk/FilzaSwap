import Foundation
import Combine

/// Rebuild the iOS icon / Launch-Services cache.
///
/// Real mechanism (jailbreak / TrollStore+helper):
///   1. `uicache --all` — re-registers applications and rebuilds the icon cache.
///   2. Fallback: clear `/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.lsd.iconscache/Library/Caches/com.apple.IconsCache`
///      when writable, so the system regenerates icons on next SpringBoard launch.
///   3. `killall -9 SpringBoard` (respring) to apply.
///
/// Stock iOS has no `uicache` binary, no LS rebuild entitlement and no write to
/// that directory: the service reports `unavailable` instead of faking success.
@MainActor
final class IconCacheRebuilder: ObservableObject {
    static let shared = IconCacheRebuilder()

    @Published var busy = false
    @Published var logLines: [String] = []
    @Published var finishedSuccessfully = false
    @Published var failureMessage: String?

    private let iconsCacheDir =
        "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.lsd.iconscache/Library/Caches/com.apple.IconsCache"

    var canAttempt: Bool { RootCommandRunner.shared.available }

    func rebuild() async {
        busy = true; finishedSuccessfully = false; failureMessage = nil; logLines = []
        defer { busy = false }

        guard RootCommandRunner.shared.available else {
            failureMessage = RootError.unavailable(
                "Rebuild Icon Cache needs a jailbreak, or TrollStore with the root helper. " +
                "Stock iOS provides no uicache and no write access to the system icon cache."
            ).localizedDescription
            return
        }

        do {
            append("Refreshing application registrations (uicache --all)…")
            if FileManager.default.fileExists(atPath: "/usr/bin/uicache") {
                let r = try RootCommandRunner.shared.run("/usr/bin/uicache", args: ["--all"])
                append(r.out.trimmingCharacters(in: .whitespacesAndNewlines)
                        .split(separator: "\n").prefix(20).joined(separator: "\n"))
            } else {
                append("uicache binary absent; using Launch Services rebuild fallback.")
                try RootCommandRunner.shared.run("/usr/bin/lsappinfo", args: ["rebuild", "-all"])
            }

            if FileManager.default.isWritableFile(atPath: iconsCacheDir) {
                append("Clearing generated IconsCache directory…")
                try? FileManager.default.removeItem(atPath: iconsCacheDir)
            } else {
                append("IconsCache directory not writable; continuing with registration refresh.")
            }

            append("Restarting SpringBoard to regenerate icons…")
            if PrivilegeManager.shared.fullyRooted {
                try RootCommandRunner.shared.run("/usr/bin/killall", args: ["-9", "SpringBoard"])
            }
            finishedSuccessfully = true
            append("Icon cache rebuild requested. SpringBoard reload applies the new icons.")
        } catch {
            failureMessage = error.localizedDescription
            append("Failed: \(error.localizedDescription)")
        }
    }

    private func append(_ line: String) {
        logLines.append(line)
    }
}
