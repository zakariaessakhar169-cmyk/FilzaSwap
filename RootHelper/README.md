# privhelper — privileged helper

See `../docs/BUILD_AND_TIPA.md` §6 for the full protocol table.

Build (macOS, arm64 device slice):

```bash
clang -arch arm64 \
  -isysroot $(xcrun --sdk iphoneos --show-sdk-path) \
  -O2 privhelper.c -o privhelper
```

- Jailbreak: install to `/usr/local/bin/filedeck-helper` (or launchd as root).
- TrollStore: embed the binary in `FileDeck.app/privhelper`; it is signed with
  `com.apple.private.persona-mgmt` and spawned through the same root-spawn path
  as TrollStore's `TSUtil.spawnRoot` (see `Sources/FileDeck/Gated/RootCommandRunner.swift`).
- The helper whitelists subcommands and rejects shell metacharacters; it never
  interpolates arguments into a shell string for privileged chmod/chown.
