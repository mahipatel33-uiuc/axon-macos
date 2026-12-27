#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p .build
swiftc -module-cache-path .build/modules Sources/AXON/Models/*.swift Sources/AXON/Engines/CommandParser.swift Sources/AXON/Engines/ThoughtPatternEngine.swift Sources/AXON/Storage/LocalStore.swift Tools/Restart.swift -o .build/RestartCheck
dir=$(mktemp -d .build/restart.XXXXXX)
.build/RestartCheck write "$dir"
sleep 1
.build/RestartCheck pause "$dir"
sleep 1
.build/RestartCheck verify "$dir"
rmdir "$dir"
