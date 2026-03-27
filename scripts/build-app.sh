#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PRODUCT_NAME="LLMNotch"
EXECUTABLE_NAME="LLMNotch"
CONFIGURATION="${CONFIGURATION:-release}"
BUILD_DIR="$ROOT_DIR/.build/$CONFIGURATION"
APP_DIR="$ROOT_DIR/dist/$PRODUCT_NAME.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
PLIST_TEMPLATE="$ROOT_DIR/App/Info.plist"
SIGNED_IDENTITY="${APPLE_SIGN_IDENTITY:-}"

echo "Building $PRODUCT_NAME ($CONFIGURATION)..."
swift build -c "$CONFIGURATION" --product "$PRODUCT_NAME"

BIN_PATH="$BUILD_DIR/$EXECUTABLE_NAME"
if [[ ! -x "$BIN_PATH" ]]; then
  echo "Expected binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "Assembling app bundle..."
rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/$EXECUTABLE_NAME"
cp "$PLIST_TEMPLATE" "$CONTENTS_DIR/Info.plist"

if [[ -d "$ROOT_DIR/App/Resources" ]]; then
  cp -R "$ROOT_DIR/App/Resources/." "$RESOURCES_DIR/"
fi

if [[ -n "$SIGNED_IDENTITY" ]]; then
  echo "Signing app bundle with identity: $SIGNED_IDENTITY"
  codesign --force --deep --options runtime --sign "$SIGNED_IDENTITY" "$APP_DIR"
else
  echo "Skipping code signing. Set APPLE_SIGN_IDENTITY to sign the bundle."
fi

echo
echo "Built app bundle:"
echo "  $APP_DIR"
echo
echo "Run it with:"
echo "  open \"$APP_DIR\""
