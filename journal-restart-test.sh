#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p .build
swiftc -j 4 -module-cache-path .build/modules Sources/AXON/Journal/Journal{Models,Vault,Intelligence,Session,Provider}.swift Sources/AXON/Engines/CommandParser.swift Tools/JournalRestart.swift -o .build/JournalRestart
dir=$(mktemp -d .build/journal.XXXXXX)
.build/JournalRestart write "$dir"
.build/JournalRestart read "$dir"
rmdir "$dir"
