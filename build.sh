#!/bin/sh
# Build DocuPrint_M218fw_Driver.pkg from source.
# Requires: macOS with Xcode Command Line Tools (clang, swiftc, pkgbuild).
set -e

cd "$(dirname "$0")"
ROOT=$(pwd)
BUILD="$ROOT/.build"
rm -rf "$BUILD"
mkdir -p "$BUILD"

echo "==> Compiling HBPL2 encoder (foo2hbpl2) ..."
clang -O2 -I vendor -o "$BUILD/foo2hbpl2" \
    vendor/foo2hbpl2.c vendor/jbig.c vendor/jbig_ar.c -lm

echo "==> Compiling PDF renderer (Swift + CoreGraphics) ..."
swiftc -O render.swift -o "$BUILD/render_pdf"

echo "==> Staging package payload ..."
PAYLOAD="$BUILD/root"
mkdir -p "$PAYLOAD/Library/Printers/M218fw"
mkdir -p "$PAYLOAD/Library/Printers/PPDs/Contents/Resources"
mkdir -p "$BUILD/scripts"

cp "$BUILD/foo2hbpl2" "$BUILD/render_pdf" m218hbpl \
    "$PAYLOAD/Library/Printers/M218fw/"
cp Fuji_Xerox-DocuPrint_M218fw.ppd \
    "$PAYLOAD/Library/Printers/PPDs/Contents/Resources/"
cp postinstall "$BUILD/scripts/postinstall"
chmod 755 "$PAYLOAD/Library/Printers/M218fw/"* "$BUILD/scripts/postinstall"

echo "==> Building pkg ..."
pkgbuild \
    --root "$PAYLOAD" \
    --scripts "$BUILD/scripts" \
    --identifier com.docuprint.m218fw.driver \
    --version 1.3 \
    --install-location / \
    --ownership recommended \
    "$ROOT/DocuPrint_M218fw_Driver.pkg"

echo ""
echo "Done: $ROOT/DocuPrint_M218fw_Driver.pkg"
echo "Double-click the pkg to install. It registers the M218fw print queue automatically."
