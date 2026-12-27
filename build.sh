#!/bin/sh
set -eu
cd "$(dirname "$0")"
./swift-local build -c release
bundle=AXON.app/Contents
mkdir -p "$bundle/MacOS" "$bundle/Resources" .build/AXON.iconset
swiftc -module-cache-path .build/modules Sources/AXON/DesignSystem/Ocean.swift Resources/Icon.swift -o .build/icon
.build/icon
swift -module-cache-path .build/modules Resources/PackIcon.swift
cp Resources/Info.plist "$bundle/"
cp .build/release/AXON "$bundle/MacOS/AXON.next"
mv "$bundle/MacOS/AXON.next" "$bundle/MacOS/AXON"
codesign --force --sign - AXON.app
codesign --verify --strict AXON.app
