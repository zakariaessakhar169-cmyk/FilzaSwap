# Build & .tipa packaging guide

All compilation, codesigning and `.tipa` production must happen on **macOS + Xcode**. This Linux source drop cannot produce a signed binary; the steps below reproduce it exactly.

## 0. Prerequisites

- macOS Ventura/Sequoia, Xcode 15 or newer, Command Line Tools.
- `brew install xcodegen zip ldid libarchive`
- Apple developer account (free profile works for stock/debug builds only, 7-day resign).
- For TrollStore profile: a device running a TrollStore-compatible iOS (14.0b2–16.6.1, 16.7 RC, 17.0) with TrollStore installed.
- For jailbreak profile: a jailbroken device (Dopamine/roothide/palera1n/Xina) and Theos.

## 1. Generate the Xcode project

```bash
cd FileDeck
xcodegen generate
open FileDeck.xcodeproj
```

Select the `FileDeck` scheme, a generic iOS device or simulator, and build (`Cmd+B`) once to fetch the ZIPFoundation SPM package.

## 2. Pick a privilege profile

Edit `project.yml`:

```yaml
CODE_SIGN_ENTITLEMENTS: Entitlements/stock.plist        # normal build
# CODE_SIGN_ENTITLEMENTS: Entitlements/trollstore.plist # TrollStore build
# CODE_SIGN_ENTITLEMENTS: Entitlements/jailbreak.plist  # jailbreak build
```

Re-run `xcodegen generate` after editing.

## 3. Stock / developer build

1. Signing & Capabilities → choose your Team; leave entitlements empty.
2. Deploy to device via developer certificate. Only container-scoped features work.

## 4. TrollStore build (.tipa)

A `.tipa` is a renamed IPA with TrollStore metadata; TrollStore itself applies the CoreTrust fakesign and preserves entitlements on install.

1. Set `CODE_SIGN_ENTITLEMENTS` to `Entitlements/trollstore.plist`.
2. Build a **Release** archive: Product → Archive.
3. In the Organizer, Export → **App Store / Ad Hoc** is not required; instead export an unsigned IPA:
   - Use `xcodebuild -scheme FileDeck -configuration Release -sdk iphoneos -derivedDataPath build archive`
   - Export with `xcodebuild -exportArchive -exportOptionsPlist export-unsigned.plist` where the plist contains `{"method":"ad-hoc","signingStyle":"manual"}` and no team.
4. (Optional, recommended) fakesign Mach-O with the entitlements before import:
   ```bash
   ldid -SEntitlements/trollstore.plist build/…/Payload/FileDeck.app/FileDeck
   ```
5. Embed the privileged helper: copy `RootHelper/privhelper` (compiled for `arm64`, see below) into `Payload/FileDeck.app/privhelper`, then:
   ```bash
   cd build/…/Payload && zip -r ../FileDeck.tipa FileDeck
   ```
6. Transfer `FileDeck.tipa` to the device, open it in TrollStore → Install.
7. Root helper is spawned via the `persona-mgmt` path the same way `TSUtil spawnRoot` does; see `Sources/FileDeck/Gated/RootCommandRunner.swift`.

> TrollStore supported versions: iOS 14.0 beta 2 – 16.6.1, 16.7 RC (20H18), 17.0. 16.7.x (non-RC) and 17.0.1+ are unsupported. Root spawning for non-root processes is not permitted on iOS 17.6 / 18.0+.

## 5. Jailbreak build

1. `CODE_SIGN_ENTITLEMENTS: Entitlements/jailbreak.plist`.
2. Compile the helper with Theos or plain clang targeting arm64:
   ```bash
   clang -arch arm64 -isysroot $(xcrun --sdk iphoneos --show-sdk-path) \
         -O2 RootHelper/privhelper.c -o privhelper
   ```
   Install it to `/usr/local/bin/filedeck-helper` (or launchd daemon) on the jailbroken device; `RootCommandRunner` calls it with the jailbreak prefix (rootless: `/var/jb`).
3. Package optionally as a `.deb` with Theos (`make package FINAL=aftermake`); the app itself can also be sideloaded through TrollStore on a jailbroken device.

## 6. Root helper protocol (`RootHelper/privhelper.c`)

Invoked as: `privhelper <subcommand> [args…]`

| Subcommand | Equivalent | Notes |
|---|---|---|
| `chmod <mode> <path>` | `chmod` | mode octal, e.g. `0755` |
| `chown <uid>[:<gid>] <path>` | `chown` | jailbreak only |
| `rm -rf <path>` | `rm` | delete |
| `mkdir -p <path>` | `mkdir` | |
| `touch <path>` | `touch` | |
| `du <path>` | `du -sk` | size reporting |
| `uicache` | `uicache --all` | rebuild registration + icons |
| `respring` | `killall -9 SpringBoard` | icon refresh after uicache |
| `dpkg <args>` | `dpkg -i file.deb` | jailbreak only |
| `kill <name>` | `killall` | |

The helper whitelists subcommands; arguments are validated (no shell interpolation).

## 7. What cannot be packaged here

- No signed `.tipa` binary can be produced on Linux; signing requires the macOS toolchain above.
- Stock builds cannot unlock root features regardless of packaging.
