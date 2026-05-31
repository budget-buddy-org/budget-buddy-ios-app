#!/bin/zsh

# ci_post_xcodebuild.sh

SCRIPT_DIR="${0:A:h}"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

if [[ -d "$CI_APP_STORE_SIGNED_APP_PATH" ]]; then
  mkdir -p "$REPO_ROOT/TestFlight"

  git -C "$REPO_ROOT" log -1 --pretty=format:"%B" \
    > "$REPO_ROOT/TestFlight/WhatToTest.en-US.txt"
fi
