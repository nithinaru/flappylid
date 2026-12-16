#!/bin/bash
# builds release + launches
set -e
cd "$(dirname "$0")"
swift build -c release
./.build/release/FlappyLid
