# Entitlements used by FileDeck

Each profile lives in `Entitlements/`. Banned entitlements (crash on A12+ iOS 15+ without a PPL bypass) are deliberately **not** listed: `com.apple.private.cs.debugger`, `dynamic-codesigning`, `com.apple.private.skip-library-validation`.

## Common (trollstore.plist + jailbreak.plist)

| Entitlement | Value | Purpose |
|---|---|---|
| `platform-application` | `true` | Marks the binary as a system-level application; required for the unsandbox entitlements below to function. Side effect: some IOKit/client access tightens, needing extra exceptions. |
| `com.apple.private.security.no-sandbox` | `true` | Disables the App Sandbox for the main process. |
| `com.apple.private.security.storage.AppDataContainers` | `true` | Lets the unsandboxed app still reach its own data container and other app data containers. |
| `com.apple.private.persona-mgmt` | `true` | Allows spawning binaries with an arbitrary UID/GID (root helper). TrollStore: supported on its compatible range; non-root root spawn blocked on iOS 17.6 / 18.0+. |
| `com.apple.private.security.container-manager` | `true` | Container creation/deletion/move APIs. |
| `com.apple.private.MobileContainerManager.allowed` | `true` | Access to `MCMContainerManager` (app bundle/data/group containers enumeration). |
| `com.apple.private.MobileInstallationHelperService.allowed` | `true` | Talks to the mobile installation helper (app listing/install state). |
| `com.apple.lsapplicationworkspace.rebuildappdatabases` | `true` | Triggers Launch Services database refresh (part of icon-cache rebuild). |
| `com.apple.springboard.opensensitiveurl` | `true` | Opens URLs/apps that SpringBoard normally restricts. |
| `com.apple.security.exception.files.absolute-path.read-write` | paths array | R/W exceptions for `/`, `/private/var/mobile` (and `/var/jb` on rootless jailbreak). |

## Jailbreak-only additions

| Entitlement | Purpose |
|---|---|
| `com.apple.private.MobileInstallationHelperService.install` | Drive installation of IPAs/container changes on a jailbroken installd. |
| `/var/jb` path exception | Rootless/roothide jailbreak prefix (Dopamine rootless). |

## What TrollStore cannot grant (requires jailbreak)

- `CS_PLATFORMIZED` / proper `TF_PLATFORM` platformization.
- A persistent launch daemon (`launchd` job) as root.
- Tweak injection into system processes (needs `TF_PLATFORM`, userland PAC bypass, PMAP trust bypass).
- Kernel-protected file writes regardless of absolute-path exceptions.

## Stock profile

`Entitlements/stock.plist` contains no private keys. All privilege checks fall back to the sandbox path; gated features display their limitation instead of failing silently.
