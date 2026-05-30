#!/bin/bash

#  ci_post_xcodebuild.sh

if [[ -d "$CI_APP_STORE_SIGNED_APP_PATH" ]]; then
  TESTFLIGHT_DIR_PATH=TestFlight
  mkdir -p $TESTFLIGHT_DIR_PATH
  git log -1 --pretty=format:"%B" > $TESTFLIGHT_DIR_PATH/WhatToTest.en-US.txt
fi
