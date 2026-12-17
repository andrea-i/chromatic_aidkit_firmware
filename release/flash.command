#!/bin/bash
# macOS: double-click this file in Finder to flash the Chromatic.
# (The first time, right-click it and choose Open, then Open again.)
cd "$(dirname "$0")" || exit 1
bash ./flash.sh "$@"
status=$?
echo
read -r -p "Press Enter to close this window " _
exit $status
