# FileDeck — private GitHub build setup (unsigned IPA)

## Why GitHub Actions

- This Linux machine has **no Xcode, no iOS SDK and no Swift toolchain**
  (checked: Linux x86_64, only `clang` present). A genuine iOS build here
  is **not possible** — no IPA can be compiled or device-tested locally.
- Luis's MacBook Air (Early 2014) runs macOS Monterey 12.7.6, whose newest
  Xcode is 14.2 (Swift 5.7). FileDeck's `project.yml` asks for Xcode 15 /
  Swift 5.9, so building on that Mac is expected to fail or need project
  downgrades. A GitHub-hosted macOS runner avoids both problems.
- The workflow builds an **unsigned** IPA. Signing happens afterwards on
  Luis's side, so no Apple ID, certificate, token or password ever enters
  GitHub or this chat.

## Exact private-repo setup (Luis does this; no token in chat)

1. On github.com, signed in as himself, create a **new repository**,
   visibility **Private** (e.g. `FileDeck-hotd0g`). Do not add a README,
   .gitignore or licence if pushing an existing folder.
2. Put the FileDeck-hotd0g source (including
   `.github/workflows/build-unsigned-ipa.yml` at the repo root) into that
   private repo. Either:
   - upload via GitHub web UI ("uploading an existing file"), or
   - from his Mac Terminal, in the source folder:
     `git init && git add . && git commit -m "FileDeck hotd0g"`,
     then `git branch -M main`,
     then `git remote add origin https://github.com/<his-username>/FileDeck-hotd0g.git`,
     then `git push -u origin main`.
     Git will ask him to sign in through the browser / credential helper —
     that is the secure GitHub authorization. **Never paste a personal
     access token or password into this chat.**
3. In the repo: **Actions** tab → enable workflows if GitHub asks →
   **Build unsigned FileDeck IPA** → **Run workflow** (it also runs on
   every push to `main`).
4. When the run is green, open it and download the
   **FileDeck-unsigned-ipa** artifact (contains `FileDeck-unsigned.ipa`
   and its `.sha256`). Artifacts expire after 14 days.
5. Keep the repo private. The vendored hotd0g code is GPL-3.0-or-later;
   keep its licence/attribution files in the repo. Do not publish the
   source or the IPA publicly without deciding on GPL obligations first.

## Signing the unsigned IPA (the part hotd0g depends on)

hotd0g on iOS 15–18 needs the signature's **application-identifier** to be
`TEAMID.<the bundle ID the app is installed under>` — the Siri Shortcuts
service looks the app up by that ID and cuts the connection (error 4097)
if it names a different or wildcard ID. No Siri entitlement and no App
Group are required for hotd0g.

- Preferred: **AltStore / SideStore / Sideloadly** with his own Apple ID
  (free certificate works; 7-day expiry, 3-app limit). These keep the
  application-identifier matched to the installed bundle ID.
- ESign / Feather with a `.p12` + profile: only if the profile is not
  wildcard-mismatched — the application-identifier must still name the
  real installed bundle ID, not `*`.
- Signing services that install under their own App ID break hotd0g
  unless they offer a "match provisioning identifier" option.
- TrollStore: install a `.tipa` variant that carries an
  application-identifier; a plain unsigned IPA under TrollStore has none
  and hotd0g is cut off on iOS 16/17.
- iOS 18 only: first launch needs the FileProvider carrier folder
  (pick any folder under **On My iPhone** or iCloud Drive once).
  iOS 15/16/17 need no carrier.

## Test order

1. iOS 18 device first: install, pick carrier folder, check status/log,
   open `/private/var/mobile/Containers/Data/Application`, open TikTok's
   live data container, copy a file out, delete a test file.
   `/var` itself and some `Library`/system paths may still be refused —
   that is expected; hotd0g is not root and not a jailbreak.
2. Then iOS 17, 16, 15 (no carrier step): same container checks.
