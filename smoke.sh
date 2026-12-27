#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p .build
cp Resources/Info.plist .build/DesktopSmoke.plist
plutil -replace CFBundleIdentifier -string local.axon.desktopsmoke .build/DesktopSmoke.plist
plutil -replace CFBundleExecutable -string DesktopSmoke .build/DesktopSmoke.plist
plutil -replace CFBundleName -string DesktopSmoke .build/DesktopSmoke.plist
swiftc -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker .build/DesktopSmoke.plist -j 4 -module-cache-path .build/modules -parse-as-library -D DESKTOP_SMOKE Sources/AXON/App/Desktop.swift Sources/AXON/Journal/*.swift Sources/AXON/DesignSystem/*.swift Sources/AXON/Views/*.swift Sources/AXON/Models/*.swift Sources/AXON/Storage/*.swift Sources/AXON/Engines/*.swift Sources/AXON/Services/*.swift Tools/DesktopSmoke.swift -o .build/DesktopSmoke
