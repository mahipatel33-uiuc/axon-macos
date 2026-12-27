# Build AXON on your Mac

The package targets macOS 14 or later. Development used Swift 6.1.2 on Apple silicon. Install the Apple Command Line Tools with `xcode-select --install` if Swift is unavailable.

From the repository root, run

```sh
./swift-local test
./build.sh
open AXON.app
```

The build script compiles a release executable, creates the application bundle, renders the icon and verifies the local signature. No notarized binary is distributed. If executable permissions were lost during extraction, run `chmod +x build.sh swift-local` first.

Closing the window leaves AXON in the menu bar. Use the menu bar icon to reopen or quit. An existing AXON installation can share the same local data. Use a separate macOS account when testing against an empty library.

## Edit and test

Open Package.swift in Xcode to edit the project, or use your preferred text editor. Run `./swift-local test` from the project folder for automated tests. Rebuild with `./build.sh` after changes. If you installed a previous copy in Applications, quit it before replacing that copy.

## Back up your data separately

Use Profile → Memory and privacy to export assistant data. In Journal, choose the journal menu → Journal settings and backup → Save encrypted backup. Keep your passwords separately. A source archive cannot recover your entries or passwords.
