import Foundation

/// Privileged command dispatch.
///
/// Two backends, selected automatically:
/// 1. `euid == 0` (jailbreak process/helper): commands run directly.
/// 2. Unsandboxed TrollStore build: the bundled `privhelper` binary (signed with
///    `persona-mgmt`) is spawned. Real root elevation uses the same `spawnRoot`
///    bootstrap-persona mechanism as TrollStore's TSUtil.m; see docs/BUILD_AND_TIPA.md.
///
/// On a stock sandbox build `available == false`; callers show the documented
/// limitation instead of attempting a fake operation.
enum RootError: LocalizedError {
    case unavailable(String), execution(String, Int32)
    var errorDescription: String? {
        switch self {
        case .unavailable(let m): return m
        case .execution(let c, let code): return "Command \(c) failed (exit \(code))."
        }
    }
}

final class RootCommandRunner: ObservableObject {
    static let shared = RootCommandRunner()
    private let fm = FileManager.default

    var available: Bool {
        PrivilegeManager.shared.fullyRooted || PrivilegeManager.shared.rootHelperAvailable
    }

    func helperURL() -> URL? {
        if let b = Bundle.main.url(forResource: "privhelper", withExtension: nil) { return b }
        let p = "/usr/local/bin/filedeck-helper"
        return fm.fileExists(atPath: p) ? URL(fileURLWithPath: p) : nil
    }

    /// Run a whitelisted command and capture stdout/stderr.
    @discardableResult
    func run(_ launchPath: String, args: [String], outputRedirect: String? = nil) throws -> (code: Int32, out: String) {
        guard available else {
            throw RootError.unavailable("Requires a TrollStore build with the root helper, or a jailbreak.")
        }
        #if os(macOS)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = args

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let out = String(data: data, encoding: .utf8) ?? ""
            if let redirect = outputRedirect, !out.isEmpty {
                try Data(out.utf8).write(to: URL(fileURLWithPath: redirect), options: .atomic)
            }
            if process.terminationStatus != 0 {
                throw RootError.executableName(launchPath, code: process.terminationStatus)
            }
            return (process.terminationStatus, out)
        } catch let e as RootError { throw e }
        catch { throw RootError.executableName(launchPath, code: -1) }
        #else
        // iOS: posix_spawn the whitelisted helper. Output is not captured;
        // privileged operations only need the exit status.
        var pid: pid_t = 0
        var argv: [UnsafeMutablePointer<CChar>?] = ([launchPath] + args).map { strdup($0) }
        argv.append(nil)
        defer { for p in argv where p != nil { free(p) } }
        let spawnResult = posix_spawn(&pid, launchPath, nil, nil, argv, environ)
        if spawnResult != 0 { throw RootError.execution(launchPath, Int32(spawnResult)) }
        var status: Int32 = 0
        if waitpid(pid, &status, 0) < 0 { throw RootError.execution(launchPath, -1) }
        let code = (status >> 8) & 0xFF
        if code != 0 { throw RootError.execution(launchPath, code) }
        return (code, "")
        #endif
    }

    // MARK: High-level whitelisted operations

    func chmod(path: String, mode: Int) throws {
        let octal = String(mode, radix: 8)
        if PrivilegeManager.shared.fullyRooted {
            try run("/bin/chmod", args: [octal, path])
        } else if let helper = helperURL() {
            try run(helper.path, args: ["chmod", octal, path])
        } else { throw RootError.unavailable("chmod requires the root helper.") }
    }

    func chown(path: String, owner: String, group: String? = nil) throws {
        let spec = group.map { "\(owner):\($0)" } ?? owner
        if PrivilegeManager.shared.fullyRooted {
            try run("/usr/sbin/chown", args: [spec, path])
        } else if let helper = helperURL() {
            try run(helper.path, args: ["chown", spec, path])
        } else { throw RootError.unavailable("chown requires root (jailbreak).") }
    }

    func dpkgInstall(path: String) throws {
        guard PrivilegeManager.shared.fullyRooted else {
            throw RootError.unavailable(".deb installation requires a jailbreak (dpkg).")
        }
        try run("/usr/bin/dpkg", args: ["-i", path])
    }

    func removeRecursive(path: String) throws {
        if PrivilegeManager.shared.fullyRooted {
            try run("/bin/rm", args: ["-rf", path])
        } else if let helper = helperURL() {
            try run(helper.path, args: ["rm", "-rf", path])
        } else { throw RootError.unavailable("Protected-path deletion requires the root helper.") }
    }
}

private extension RootError {
    static func executableName(_ name: String, code: Int32) -> RootError { .execution(name, code) }
}
