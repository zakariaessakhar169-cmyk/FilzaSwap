# FileDeck

An original Swift / SwiftUI file manager for iOS 15–18. No Filza code, branding, or assets were reused; the design and implementation here are original.

> **hotd0g build (iOS 15–18):** this tree adds the WQ Files hotd0g sandbox
> escape (GPL-3.0-or-later) so App Manager / Files open live app containers on
> stock signing. Read `docs/HOTDOG_AND_SIGNING.md` first — iOS 18 carrier
> pick + matching application-identifier signing are required; `/var` itself
> stays refused (not root).

> **Honesty first — read this section**
>
> This repository contains **real, compilable source code**, not mockups. But what a file manager can *do* depends entirely on the signing/runtime environment, and three of them are not equivalent:
>
> | Runtime | What it grants | What it cannot do |
> |---|---|---|
> | **Stock sandbox** (normal App Store / developer signing) | Read/write the app container, iCloud Drive container, imported files. | Root uid 0, whole-filesystem browsing, `chown`, `.deb` install, real icon-cache rebuild (uicache), system cache cleaning. |
> | **TrollStore** (iOS 14.0b2–16.6.1 / 16.7 RC / 17.0) | Arbitrary entitlements: `no-sandbox`, `platform-application`, `AppDataContainers`, `persona-mgmt`; root-spawned helper on supported versions. | No launch daemon, no `TF_PLATFORM`, no tweak injection; root spawn blocked on iOS 17.6+; not a jailbreak. |
> | **Jailbreak** (Dopamine / roothide / palera1n / Xina …) | Persistent root, dpkg/apt, `uicache`, system path writes, daemon helper. | Nothing further on this list; this is the only profile enabling every root feature. |
>
> Features that require a higher privilege level are implemented behind `PrivilegeManager.tier` and render an honest "not available on this profile" state instead of a fake success animation. See `docs/FEATURE_MATRIX.md`.

## Tabs

1. **Files** — browser, path jump, favorites, recent, clipboard history, list/grid, sort/search, multi-select, copy/cut/paste/move/delete, info + permissions, built-in viewers, share / Open-In / import from Files.
2. **Apps** — installed-app list and container actions. Full functionality requires TrollStore or jailbreak; on stock it shows this app only.
3. **Cleaner** — scans and cleans reachable junk categories; root-only system categories are gated.
4. **WebDAV** — real Wi-Fi WebDAV server (read/write/browse) with optional authentication.
5. **Settings** — accent color, hidden files, start path, default view, WebDAV port/password, about.

A **Rebuild Icon Cache** action lives in the Files home screen toolbar. It executes the real `uicache`/SpringBoard refresh path when a root helper exists; on stock it reports the limitation explicitly.

## Layout

```
project.yml                      XcodeGen definition (build on macOS with Xcode 15+)
Entitlements/                    stock.plist · trollstore.plist · jailbreak.plist
RootHelper/privhelper.c          privileged helper (chmod/chown/rm/mkdir/uicache/dpkg…)
Sources/FileDeck/
  App/                           @main, Info.plist
  Design/                        theme, custom icons, haptics, glass cards
  Core/Models · Core/Services/   models, privilege detection, FS ops, archives, stores
  Features/Files/                browser, path bar, info screen, operations
  Features/Viewers/              text, hex, plist, JSON, SQLite, media, PDF
  Features/Apps/                 app list + container actions (gated)
  Features/Cleaner/              scanner + cleaner UI (gated root categories)
  Features/WebDAV/               NWListener WebDAV server
  Features/Settings/            settings + about
  Features/Home/                 hero video slot (hero.mp4)
  Gated/                         root command runner, icon-cache rebuilder
docs/
  BUILD_AND_TIPA.md              macOS/Xcode build + TrollStore .tipa packaging steps
  FEATURE_MATRIX.md              every feature × Stock / TrollStore / Jailbreak
  ENTITLEMENTS.md                every entitlement explained
```

## Quick start (macOS)

```bash
brew install xcodegen zip
cd FileDeck
xcodegen generate
open FileDeck.xcodeproj
```

Choose signing profile in `project.yml` → `CODE_SIGN_ENTITLEMENTS`, then read `docs/BUILD_AND_TIPA.md` for `.tipa` packaging.

## Notes on non-working items on stock iOS

- `/` root listing, `/var/mobile/Containers`, `chown`, `.deb`, icon rebuild: unavailable by Apple's sandbox enforcement; no code can change this without a jailbreak or TrollStore profile.
- `.rar` extraction needs the proprietary `unrar` binary bundled inside the root helper; ZIP/GZ/TAR are handled in-app (GZ through the helper profile).
- The hero home-screen video loads `hero.mp4` from the app bundle; drop your file at `Sources/FileDeck/Assets/hero.mp4` (no video file ships with this source drop).

## What this source drop already implements for real

| Area | Real implementation in this drop |
|---|---|
| Files browser | Path bar + jump, hidden toggle, list/grid, sort, search, favorites, recent, clipboard history, multi-select copy/cut/paste/move/delete, rename, new file/folder, zip |
| Info screen | Size/dates/owner/group/mode display; working in-container `chmod`; `chown` wired to the root helper |
| Viewers | Text editor, hex, plist XML/binary, JSON tree, SQLite, images, audio/video, PDF |
| Archives | ZIP create/extract (ZIPFoundation), TAR extractor, gated GZ/RAR |
| WebDAV | Working `NWListener` server: OPTIONS/PROPFIND/GET/HEAD/PUT/MKCOL/DELETE/COPY/MOVE, Basic auth, Wi-Fi IP/port, folder choice |
| Cleaner | Real scan/clean of caches, tmp, URL cache, stale imports; root-only categories gated with locks and sizes reported as 0 |
| Apps tab | Own-app entry; TrollStore/JB enumeration of bundle/data/group containers with cache/data/backup/restore/uninstall actions behind the tier check |
| Icon rebuild | Real `uicache --all` + IconsCache clear + SpringBoard kill path when rooted; honest disabled state and explanation otherwise |
| Design | Deep-black glass theme, seven accent colors, custom folder/file icon shapes, spring motion, haptics, looping hero video slot |

Cannot be produced from this Linux source environment: compiled Mach-O binary, codesigned `.ipa`/`.tipa`, or on-device testing. Build steps are in `docs/BUILD_AND_TIPA.md`.
