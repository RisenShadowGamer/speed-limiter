#!/bin/sh
# Builds speed_limiter.zip from the mod folder (the zip's root = the mod folder's contents).
set -e
cd "$(dirname "$0")"
rm -f speed_limiter.zip
(cd mod && zip -qr -X ../speed_limiter.zip .)
echo "Built speed_limiter.zip"
