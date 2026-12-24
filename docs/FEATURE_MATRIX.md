# Feature matrix: Stock · TrollStore · Jailbreak

Legend: ✅ fully works · 🟡 partial / gated (UI present, action requires higher privilege or shows an honest unsupported state) · ❌ impossible on this profile by OS enforcement.

## 1. Core file manager

| Feature | Stock sandbox | TrollStore | Jailbreak |
|---|---|---|---|
| Browse app container (Documents, tmp, Caches, Inbox) | ✅ | ✅ | ✅ |
| Browse iCloud Drive container | ✅ | ✅ | ✅ |
| Open arbitrary path bar jump (`/`, `/var`, `/Applications`…) | ❌ | 🟡 read most paths with entitlement R/W; `/System` partial | ✅ |
| Hidden files display toggle | ✅ (container only) | ✅ | ✅ |
| Symlink display / target resolution | ✅ | ✅ | ✅ |
| Owner / group display | 🟡 (own files, `mobile`) | ✅ | ✅ |
| Permissions display (`ls -l` mode bits) | 🟡 (own files) | ✅ | ✅ |
| Create / rename / copy / cut / paste / move / delete | ✅ (container) | ✅ (accessible FS) | ✅ |
| Multi-select | ✅ | ✅ | ✅ |
| Drag & drop between locations | 🟡 (drop target menus; iOS 15 has no native drag API between trees) | 🟡 | 🟡 |
| Edit permissions (chmod) | 🟡 (own files only) | ✅ | ✅ |
| Edit owner/group (chown) | ❌ | 🟡 via root helper where spawn permitted | ✅ |
| ZIP create/extract | ✅ | ✅ | ✅ |
| GZ / TAR extract | ✅ | ✅ | ✅ |
| RAR extract | ❌ (proprietary; needs bundled unrar in helper) | 🟡 via helper | ✅ |
| Install `.ipa` | ❌ | 🟡 TrollStore URL scheme `apple-magnifier://install?url=…` for signed IPAs; unsigned needs AppSync | ✅ (AppSync/installd) |
| Install `.tipa` | ❌ | ✅ via TrollStore import | ✅ |
| Install `.deb` | ❌ | ❌ no dpkg | ✅ (`dpkg -i` via helper) |
| Text viewer/editor | ✅ | ✅ | ✅ |
| Hex editor | ✅ | ✅ | ✅ |
| Plist editor (XML + binary) | ✅ | ✅ | ✅ |
| JSON viewer/editor | ✅ | ✅ | ✅ |
| SQLite viewer (read) | ✅ | ✅ | ✅ |
| Image / video / audio viewer | ✅ | ✅ | ✅ |
| PDF viewer | ✅ | ✅ | ✅ |
| Name search in folder | ✅ | ✅ | ✅ |
| Sort name / date / size / type | ✅ | ✅ | ✅ |
| List / grid view | ✅ | ✅ | ✅ |
| Favorites / bookmarks | ✅ | ✅ | ✅ |
| Recent files | ✅ | ✅ | ✅ |
| Clipboard history (in-app) | ✅ | ✅ | ✅ |
| Share sheet / Open-In / import from Files app | ✅ | ✅ | ✅ |

## 2. Root access

| Feature | Stock | TrollStore | Jailbreak |
|---|---|---|---|
| Run unsandboxed (`no-sandbox`) | ❌ | ✅ | ✅ |
| `platform-application` | ❌ | ✅ | ✅ |
| `AppDataContainers` access | ❌ | ✅ | ✅ |
| `persona-mgmt` root spawn | ❌ | 🟡 allowed ≤ supported versions; blocked 17.6+/18.0+ | ✅ |
| Persistent root helper daemon | ❌ | ❌ (launch daemon needs `CS_PLATFORMIZED`) | ✅ |
| Read/write entire `/` filesystem | ❌ | 🟡 absolute-path exception R/W; kernel-protected files still blocked | ✅ |
| uid 0 process | ❌ | 🟡 helper only, when spawn permitted | ✅ |

## 3. App management

| Feature | Stock | TrollStore | Jailbreak |
|---|---|---|---|
| List installed apps (icon/name/bundle ID/version/size) | ❌ only own app row | 🟡 `MCMContainerManager` entitlement + readable dirs; size from container stat | ✅ |
| Jump to bundle folder | ❌ | 🟡 | ✅ |
| Jump to data container / app groups | ❌ | 🟡 via `AppDataContainers` | ✅ |
| Open app | 🟡 own only | ✅ `opensensitiveurl` | ✅ |
| Clear app cache | ❌ | 🟡 helper | ✅ |
| Clear app data | ❌ | 🟡 helper | ✅ |
| Backup / restore app data | 🟡 own container | ✅ accessible containers | ✅ |
| Uninstall app | ❌ | 🟡 TrollStore list / helper | ✅ (installd/Sileo) |
| Install from `.ipa` / `.tipa` | ❌ | 🟡 (see §1) | ✅ |

## 4. WebDAV server

| Feature | Stock | TrollStore | Jailbreak |
|---|---|---|---|
| Real local HTTP/WebDAV listener (`NWListener`) | ✅ | ✅ | ✅ |
| Browse / download over Wi-Fi browser/client | ✅ (chosen folder: Documents) | ✅ (chosen folder, up to `/`) | ✅ |
| Upload / create folder / rename / delete | ✅ (writable chosen folder) | ✅ | ✅ |
| Optional username/password Basic auth | ✅ | ✅ | ✅ |
| Configurable root folder | ✅ (sandbox) | ✅ (broader) | ✅ |
| Local IP + port display / running indicator | ✅ | ✅ | ✅ |

## 5. Rebuild icon cache

| Feature | Stock | TrollStore | Jailbreak |
|---|---|---|---|
| "Rebuild Icon Cache" button visible | ✅ (disabled with reason) | ✅ | ✅ |
| Real `uicache --all` / LS database refresh | ❌ binary absent, no entitlement | 🟡 `rebuildappdatabases` entitlement; helper needed for full equivalent | ✅ |
| Clear IconsCache directory + respring fallback | ❌ path not writable | 🟡 where R/W granted | ✅ (`killall -9 SpringBoard`) |
| Progress indicator + success/fail message | ✅ honest state | ✅ | ✅ |

## 6. Cleaner

| Feature | Stock | TrollStore | Jailbreak |
|---|---|---|---|
| Scan own `Library/Caches` | ✅ | ✅ | ✅ |
| Scan own `tmp/` | ✅ | ✅ | ✅ |
| URL cache size + clear | ✅ | ✅ | ✅ |
| Inbox/imported stale files | ✅ | ✅ | ✅ |
| Per-category size, select/deselect, scan/clean buttons | ✅ | ✅ | ✅ |
| Before/after free storage shown | ✅ | ✅ | ✅ |
| App caches of other installed apps | ❌ | 🟡 helper | ✅ |
| System caches / logs (`/var/log`, systemgroup caches) | ❌ | ❌/🟡 | ✅ |
| APT/dpkg archives (`/var/cache/apt/archives`) | ❌ | ❌ | ✅ |
| Leftover tweak directories | ❌ | ❌ | ✅ |

## 7. Settings / design

| Feature | Stock | TrollStore | Jailbreak |
|---|---|---|---|
| Accent color picker, dark glass theme | ✅ | ✅ | ✅ |
| Show-hidden-files preference | ✅ | ✅ | ✅ |
| Default start path | ✅ (container) | ✅ | ✅ |
| Default list/grid view | ✅ | ✅ | ✅ |
| WebDAV port + password settings | ✅ | ✅ | ✅ |
| About page with entitlement/profile status | ✅ | ✅ | ✅ |

## Summary of what strictly requires a jailbreak

Persistent root daemon; arbitrary `chown`; `.deb`/dpkg install; full `uicache`; writes to `/System` and protected system containers; system/app-log cleaning; root shell with full PATH.
