# Handoff prompt — FileDeck iOS file manager (paste this into your build AI, attach this ZIP)

> Copy the whole of this file as the system/user prompt, keep the ZIP attached as
> the source archive. The builder must not redesign the existing architecture;
> it finishes, compiles, signs and packages what is here.

---

## 1. Role and final goal

You are an iOS/SwiftUI senior engineer. Complete **FileDeck**, an original
Swift/SwiftUI file manager for **iOS 15–18**, built from scratch with **no Filza
code, binaries, icons or branding**. The source tree in this ZIP already contains
the full architecture and most feature implementations. Your job: make it
compile cleanly in Xcode on macOS, finish the gated/root-profile features,
produce a working `.tipa` build path, and return a patch report + updated
feature status.

Non-negotiable: **everything must be real and functional. No mockups, no fake
success animations, no placeholder "root" buttons that pretend to work.** When a
capability is impossible on a profile, the UI must show the honest reason.

## 2. Source inventory (already written — read before editing)

```
FileDeck/
├── project.yml                     XcodeGen definition; SPM dep ZIPFoundation 0.9+
├── README.md                       Overview, honest status table
├── Entitlements/
│   ├── stock.plist                 Empty sandbox build
│   ├── trollstore.plist           Unsandboxed TrollStore profile
│   └── jailbreak.plist             Jailbreak profile superset
├── RootHelper/
│   ├── privhelper.c                Whitelisted privileged helper (chmod/chown/rm/mkdir/touch/du/uicache/respring/dpkg/kill)
│   └── README.md                   Build/embed instructions
├── docs/
│   ├── BUILD_AND_TIPA.md           macOS/Xcode build, ldid fakesign, .tipa packaging
│   ├── FEATURE_MATRIX.md           Every feature × Stock / TrollStore / Jailbreak
│   └── ENTITLEMENTS.md             Every entitlement explained
└── Sources/FileDeck/
    ├── App/                        @main, Info.plist, RootTabView (5 tabs)
    ├── Design/                     Theme (deep-black glass), FileIcons custom shapes, Haptics
    ├── Core/Models/               FileItem, AppEntry, CleanCategory
    ├── Core/Services/
    │   ├── PrivilegeManager.swift  tier: sandbox | trollstore | rooted; euid; helper detection
    │   ├── FileSystemService.swift listing, sort, CRUD, copy/move, chmod, capacity
    │   ├── ArchiveService.swift    ZIP create/extract, TAR reader; GZ/RAR gated honestly
    │   ├── BookmarkStores.swift    Favorites, recents, clipboard history
    │   ├── PreferencesStore.swift   Accent, hidden files, start path, view, WebDAV settings
    │   └── AppListService.swift    App enumeration + cache/data/backup/restore/uninstall actions
    ├── Features/Files/             Browser, path bar, info/chmod/chown UI, rows, rename, selection bar
    ├── Features/Viewers/           Text, Hex, Plist, JSON, SQLite, Image, Audio/Video, PDF, archive/package actions
    ├── Features/Apps/              App list + detail/actions
    ├── Features/Cleaner/          Scanner + Cleaner tab (gated root categories)
    ├── Features/WebDAV/            Real NWListener WebDAV server + settings UI
    ├── Features/Settings/           Appearance/browser/WebDAV/about matrix
    ├── Features/Home/              HeroBannerView (hero.mp4 slot) + RebuildCacheSheet
    └── Gated/
        ├── RootCommandRunner.swift Root dispatch (direct euid0 vs helper)
        └── IconCacheRebuilder.swift uicache path + IconsCache clear + SpringBoard restart
```

### Modules marked "done logic, needs integration/compile work"

- `RootCommandRunner` — needs the actual `spawnRoot` (persona bootstrap) call for
  the TrollStore profile; mirror `TSUtil.m spawnRoot` from the TrollStore repo.
- `IconCacheRebuilder` — command paths ready; verify `uicache`, `lsappinfo`,
  IconsCache directory on the target iOS version; add `ldrestart` fallback.
- `AppListService` — fallback directory scan ready; add `MCMContainerManager`
  private API calls where entitlements allow, guarded by `NSClassFromString`.
- `ArchiveService` — implement real GZ decode for the helper profile; RAR stays
  an explicit unsupported state unless a bundled unrar binary is supplied.

## 3. Non-negotiable platform facts (do not "solve" these away)

1. **Stock App Store/developer build**: app sandbox only. Reachable: Documents,
   tmp, Caches, Inbox, iCloud container, imported files. Impossible: `/` root
   browsing, other-app containers, `chown`, `.deb` install, real icon-cache
   rebuild, system cleaning.
2. **TrollStore** (supported: iOS 14.0b2–16.6.1, 16.7 RC, 17.0): arbitrary
   entitlements via CoreTrust fakesign; unsandboxed + broad path exceptions;
   root helper spawning on supported versions. **Impossible**: launch daemon
   (`CS_PLATFORMIZED`), proper platformization, tweak injection; root spawn for
   non-root processes blocked on iOS 17.6 / 18.0+. Banned entitlements that
   crash on A12+ iOS 15+: `com.apple.private.cs.debugger`, `dynamic-codesigning`,
   `com.apple.private.skip-library-validation` — never add them.
3. **Jailbreak** (Dopamine/roothide/palera1n/Xina…): persistent uid 0, dpkg/apt,
   `uicache --all`, system writes, daemon helper. Rootless paths are prefixed
   `/var/jb`.
4. Runtime detection already lives in `PrivilegeManager`; every privileged action
   flows through it or `RootCommandRunner`. Keep that pattern.
5. TrollStore `.tipa` = IPA renamed `.tipa`; TrollStore applies fakesign and
   preserves entitlements on install. This Linux source tree cannot be signed;
   the build must happen on macOS (see `docs/BUILD_AND_TIPA.md`).

## 4. Build environment and commands

- macOS, Xcode 15+ (Swift 5.9), iOS 15 minimum deployment, device family iPhone+iPad.
- ```bash
  brew install xcodegen zip ldid libarchive
  cd FileDeck
  xcodegen generate
  open FileDeck.xcodeproj
  ```
- SPM: ZIPFoundation (ZIP create/extract). SQLite3 linked via `OTHER_LDFLAGS -lsqlite3`.
- Three signing profiles switch by changing `CODE_SIGN_ENTITLEMENTS` in `project.yml`
  (`stock.plist` / `trollstore.plist` / `jailbreak.plist`), then regenerate.
- Device-side install:
  - Stock: normal developer signing; only container features.
  - TrollStore: Release archive → unsigned export → `ldid -SEntitlements/trollstore.plist FileDeck`
    → embed `privhelper` in the app bundle → zip Payload to `.tipa` → install in TrollStore.
  - Jailbreak: jailbreak entitlements; compile `privhelper.c` arm64, install as
    `/usr/local/bin/filedeck-helper` (or launchd daemon); optional `.deb` via Theos.
- Fix every compiler error and warning; do not weaken types to silence warnings.

## 5. Entitlements profile (see `docs/ENTITLEMENTS.md` for full table)

- TrollStore/jailbreak: `platform-application`,
  `com.apple.private.security.no-sandbox`,
  `com.apple.private.security.storage.AppDataContainers`,
  `com.apple.private.persona-mgmt`,
  `com.apple.private.security.container-manager`,
  `com.apple.private.MobileContainerManager.allowed`,
  `com.apple.private.MobileInstallationHelperService.allowed`,
  `com.apple.lsapplicationworkspace.rebuildappdatabases`,
  `com.apple.springboard.opensensitiveurl`,
  `com.apple.security.exception.files.absolute-path.read-write`.
- Jailbreak adds `…MobileInstallationHelperService.install` and `/var/jb` path exception.
- Stock: no private keys.

## 6. Prioritized remaining work

### P0 — must compile and run on simulator/device stock build
1. `xcodegen generate`; resolve all errors; verify no API above iOS 15
   (forbidden: `NavigationStack`, `.searchable` is allowed, `LabeledContent`,
   `.scrollContentBackground`, `.draggable` iOS16-only, `AsyncImage`).
2. Wire every sheet/alert state so no dead buttons: import, rename, new
   folder/file, jump path, share, info, viewer routing.
3. Verify WebDAV end-to-end on a real LAN: OPTIONS/PROPFIND/GET/HEAD/PUT/MKCOL/
   DELETE/COPY/MOVE against a browser and a WebDAV client; confirm Basic auth.
4. Verify viewers: text save, hex render, plist binary+XML, JSON tree, SQLite
   tables/rows, media playback, PDF render.
5. Cleaner scan/clean on the app container; before/after free-space numbers real.
6. Hero banner: auto-load `Sources/FileDeck/Assets/hero.mp4` if present; keep the
   animated-gradient fallback when absent. Never render a black/broken player.

### P1 — TrollStore profile
7. Real root-spawn helper launch (persona bootstrap like TrollStore `spawnRoot`);
   `RootCommandRunner` must succeed when `priv.broadAccess && helper present`.
8. App tab: enumerate bundle/data/group containers; jump buttons open paths;
   clear cache/data/backup/restore through the helper; uninstall via TrollStore
   list or helper; install `.ipa/.tipa` via share sheet → TrollStore.
9. Unsandboxed path browsing with the absolute-path exception; path bar accepts
   `/var`, `/private`, `/Applications`, `/var/mobile/Containers` when readable.
10. chmod on arbitrary readable files; chown gated to rooted tier.

### P2 — Jailbreak profile
11. `dpkg -i` for `.deb`; real `uicache --all`, IconsCache clear, `killall -9
    SpringBoard`; report progress lines and exit status honestly.
12. System categories in Cleaner: `/var/log`, system caches, `/var/cache/apt/archives`
    (rootless: `/var/jb` prefix), other-app `Library/Caches`.
13. Rootless path prefixing in the helper for `/var/jb…`.

### P3 — polish
14. Drag-and-drop between folders (iOS 15: drop-target menus; native drag only
    `if #available(iOS 16, *)`).
15. App icon set and custom launch screen; export the custom folder/file icon
    shapes to an asset catalog.
16. Optional RAR via bundled `unrar`; GZ decode in the helper.
17. Settings: sort persistence already present; add per-folder sort memory.

## 7. Tab-by-tab acceptance criteria

- **Files**: root locations + favorites + recent + clipboard on home; breadcrumb
  path bar; typed path jump; list/grid; four sort orders; hidden-file toggle;
  multi-select copy/cut/paste/zip/share/delete; info screen with real metadata,
  working chmod, gated chown; viewers listed above; share sheet and Files import.
- **Apps**: rows with icon/name/bundle ID/version/size; detail sheet with bundle,
  data and group paths; actions gated per `FEATURE_MATRIX.md`; no fake uninstall.
- **Cleaner**: total junk, per-category size/count, selectable categories,
  Scan/Clean buttons, freed bytes before/after; locked root categories show lock
  and zero size until rooted.
- **WebDAV**: start/stop toggle, green/red status, real LAN IP + port, address
  copyable, Basic auth optional, served folder choice, all write methods working.
- **Settings**: seven accent colors, hidden toggle, start path, default view,
  WebDAV port/user/pass, profile/UID/about, compatibility matrix screen, reset.
- **Rebuild Icon Cache**: top-level Files action; progress log; success/fail
  state; disabled-with-reason on stock; real command path rooted.

## 8. Coding rules

- SwiftUI first; UIKit wrappers only where required (AVPlayerViewController,
  PDFView, UIActivityViewController, NWListener).
- Keep `PrivilegeManager.tier` as the single gate; feature code never silently
  attempts privileged syscalls on stock.
- Original assets only; custom icons are the Swift shapes in `Design/FileIcons.swift`.
- Localize user-facing strings in code (no external `.strings` requirement).
- No third-party UI kits beyond ZIPFoundation.
- Preserve the folder/file naming in this tree; add files inside the existing
  feature folders.
- Every TODO must reference the profile it depends on (Stock/TrollStore/Jailbreak).

## 9. Open inputs the requester must supply (ask back if missing)

1. Actual Cleaner GitHub repository URL — only then merge its real source; the
   current built-in scanner stays otherwise.
2. Hero video file (`hero.mp4`) — drop into `Sources/FileDeck/Assets/`.
3. Target device/iOS version and available profile (stock / TrollStore version /
   jailbreak tool) so entitlements and helper path are chosen correctly.
4. App bundle identifier and display name preference.

## 10. What the builder must return

1. Patch/diff summary and full regenerated source tree.
2. Xcode build log summary: warnings/errors resolved; deployment target iOS 15.
3. `.tipa` packaging instructions actually repeated and verified against the
   chosen profile; helper binary build command output.
4. Updated `FEATURE_MATRIX.md` with checked status per profile (✅/🟡/❌).
5. A short test plan executed on simulator (stock) and notes for device testing.
6. Any feature that still cannot work, stated with the exact OS-level reason.
