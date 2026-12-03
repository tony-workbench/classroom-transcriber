#!/bin/bash
set -e
cd "$(dirname "$0")"
printf '\nPreparing local classroom transcription. This downloads Python packages.\n'
if [[ "$(uname -m)" != arm64 ]]; then echo 'Apple Silicon is required.'; exit 1; fi
PYTHON="$(command -v python3.12 || command -v python3)"
"$PYTHON" -c 'import sys; assert sys.version_info[:2] == (3,12), "The tested lock files require Python 3.12"'
"$PYTHON" -m venv .venv
.venv/bin/python -m pip install -r requirements-lock.txt
"$PYTHON" -m venv .summary-venv
.summary-venv/bin/python -m pip install -r summary-requirements-lock.txt
"$PYTHON" -m venv .whisper-mlx-venv
.whisper-mlx-venv/bin/python -m pip install -r whisper-mlx-requirements-lock.txt
mkdir -p 'ClassroomTranscriber.app/Contents/MacOS'
swiftc -swift-version 5 -O ClassroomApp.swift -o 'ClassroomTranscriber.app/Contents/MacOS/ClassroomApp'
cp Info.plist 'ClassroomTranscriber.app/Contents/Info.plist'
printf '\nApp built. Next follow README to download the models.\n'
read -r -p 'Press Return to close. ' _
