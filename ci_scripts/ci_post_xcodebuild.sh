#!/bin/zsh

#  ci_post_xcodebuild.sh

set -ex

echo "===== Xcode Cloud TestFlight Notes Debug ====="
echo "PWD: $(pwd)"
echo "CI_WORKSPACE: ${CI_WORKSPACE:-<not set>}"
echo "CI_APP_STORE_SIGNED_APP_PATH: ${CI_APP_STORE_SIGNED_APP_PATH:-<not set>}"
echo "Repository contents:"
ls -la "${CI_WORKSPACE:-.}"

TESTFLIGHT_DIR_PATH="${CI_WORKSPACE}/TestFlight"
NOTES_FILE_PATH="${TESTFLIGHT_DIR_PATH}/WhatToTest.en-US.txt"

echo "Target TestFlight dir: $TESTFLIGHT_DIR_PATH"
echo "Target notes file: $NOTES_FILE_PATH"

if [[ -d "$CI_APP_STORE_SIGNED_APP_PATH" ]]; then
  echo "Signed app path exists. Creating TestFlight notes..."

  mkdir -p "$TESTFLIGHT_DIR_PATH"

  git log -1 --pretty=format:"%B" > "$NOTES_FILE_PATH"

  echo ""
  echo "Created notes file:"
  ls -la "$TESTFLIGHT_DIR_PATH"

  echo ""
  echo "Notes contents:"
  cat "$NOTES_FILE_PATH"

  echo ""
  echo "Searching for WhatToTest files:"
  find "$CI_WORKSPACE" -name "WhatToTest*" -print
else
  echo "CI_APP_STORE_SIGNED_APP_PATH does not exist:"
  echo "$CI_APP_STORE_SIGNED_APP_PATH"
  echo "Skipping TestFlight notes generation."
fi

echo "===== End TestFlight Notes Debug ====="
