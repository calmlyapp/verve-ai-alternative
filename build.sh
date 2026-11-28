#!/bin/sh
# Fetches the app source (calmlyapp/ai-interview-copilot) and builds it.
set -e
cd "$(dirname "$0")"
if [ ! -f app/build.sh ]; then git submodule update --init --recursive; fi
./app/build.sh
