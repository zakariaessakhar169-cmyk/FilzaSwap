# FileDeck + hotd0g (iOS 15–18)

Minimal change on top of the working FileDeck source: the hotd0g sandbox
escape from WQ Files v0.9.92 (GPL-3.0-or-later, see
`Sources/FileDeck/Hotdog/ATTRIBUTION.md` + `LICENSE-GPL-3.0.txt`) so the
App Manager and file browser can open **live** app containers on stock
signing. Startup, UI and features are otherwise unchanged.

## What it opens / what stays refused

- Opens: `/private/var/mobile/Containers/Data/Application` (live app data,
  e.g. TikTok), `.../Shared/AppGroup`, `/private/var/mobile/Media`.
- Bundle containers (`/private/var/containers/Bundle/Application`) are merged
  in only when readable; names/icons fall back to bundle ID.
- Refused by design: `/var` itself, most of `/private/var/mobile/Library`
  on iOS 15–18, root-owned system paths. hotd0g is **not root and not a
  jailbreak**; chown/.deb/uicache/uninstall still need a jailbreak.

## First run

1. iOS 18: Settings → **hotd0g access** → *Pick carrier folder* → choose any
   folder under **On My iPhone** (or iCloud Drive). One time only; the folder
   is not read, only its FileProvider bookmark is kept.
   iOS 15/16/17: no carrier needed.
2. Tap **Test access**. Success = app data containers listed; Apps tab then
   shows live containers, Files home shows App Data / App Groups / Media.
3. If refused, read the status + **hotd0g log** in the same section before
   changing anything. Error 4097 almost always means signing (below).

## Signing (the part that decides whether hotd0g works)

hotd0g needs the signature's **application-identifier** to be
`TEAMID.<bundle ID the app is installed under>`. No Siri entitlement and no
App Group are required. Never send an Apple ID password, certificate or
token in chat; sign on your own device/Mac.

- **AltStore / SideStore / Sideloadly** with your Apple ID: preferred, free
  certificate works (7 days, 3-app limit), identifier stays matched.
- **ESign / Feather** with your own `.p12` + `.mobileprovision`: works only
  if the profile is **not wildcard-mismatched** — application-identifier must
  name the real installed bundle ID (`com.filedeck.app` unless the signer
  changes it, in which case both must change together). If ESign offers
  "match provisioning identifier" / keep bundle ID, use it. A signing service
  that installs under its own App ID breaks hotd0g (4097) unless it matches.
- **TrollStore**: needs a `.tipa` carrying an application-identifier; a plain
  unsigned IPA installed by TrollStore has none and hotd0g is cut off on
  iOS 16/17.
- Build: `.github/workflows/build-unsigned-ipa.yml` produces the unsigned IPA
  on a macOS runner; see `docs/GITHUB-PRIVATE-BUILD-SETUP.md`. Keep the repo
  private; do not publish source/IPA without GPL source obligations.

## Crash-test checklist (device, iOS 18 first)

Current source was reported working; an earlier version crashed at startup.
Verify no regression, in order:

1. Cold launch ×3 (after install, after reboot, after carrier pick).
2. Settings → hotd0g: pick carrier, Test access, open log, Reset grants,
   Test again.
3. Apps tab: scan completes without freeze; open TikTok → *Open live data
   container*; browse Documents/Library; copy a small file out; rename and
   delete a throwaway file; Clear cache with TikTok closed.
4. Files: App Data / Media locations; jump to
   `/private/var/mobile/Containers/Data/Application`; jump to `/var`
   (must show a clean refusal, not crash).
5. Viewers on container files: text, hex, plist/JSON, SQLite, image, PDF;
   one very large file each (caps must prevent memory kill).
6. Archive: zip a container folder; extract it; extract a tar with `../`
   entries (must refuse).
7. WebDAV: start/stop, wrong port in prefs, PROPFIND/GET/PUT/DELETE from
   another device; malformed request must not crash the server.
8. Cleaner scan/clean; background/foreground during Apps scan and WebDAV.
9. Repeat 1–4 on iOS 17, 16, 15 (no carrier step).

Not device-verified until Luis runs this on his iOS 18 iPhone.
