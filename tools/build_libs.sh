#!/bin/zsh
# Compile libusb et libmtp (LGPL 2.1) en bibliothèques dynamiques pour macOS 14, dans vendor/ (hors git).
# Sources officielles, contrôlées par leur empreinte SHA-256. Servent au transfert USB (MTP) vers la Huion Note E.
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD/vendor"
[ -f "$ROOT/lib/libmtp.dylib" ] && [ -f "$ROOT/lib/libusb.dylib" ] && exit 0

WORK="$(mktemp -d /tmp/mkobo-libs.XXXXXX)"   # chemin sans espace : exigé par les scripts configure
trap 'rm -rf "$WORK"' EXIT
P="$WORK/prefix"
mkdir -p "$ROOT/lib" "$ROOT/include" "$ROOT/licenses"

fetch() {   # url sha256 fichier
    curl -fsSL "$1" -o "$WORK/$3"
    echo "$2  $WORK/$3" | shasum -a 256 -c - >/dev/null || { echo "Empreinte inattendue : $3" >&2; exit 1; }
    tar -xf "$WORK/$3" -C "$WORK"
}
fetch https://github.com/libusb/libusb/releases/download/v1.0.30/libusb-1.0.30.tar.bz2 \
      fea36f34f9156400209595e300840767ab1a385ede1dc7ee893015aea9c6dbaf libusb.tar.bz2
fetch https://downloads.sourceforge.net/project/libmtp/libmtp/1.1.23/libmtp-1.1.23.tar.gz \
      74a2b6e8cb4a0304e95b995496ea3ac644c29371649b892b856e22f12a0bdeed libmtp.tar.gz

export MACOSX_DEPLOYMENT_TARGET=14.0
export CFLAGS="-O2 -arch arm64 -arch x86_64 -mmacosx-version-min=14.0"
export LDFLAGS="-arch arm64 -arch x86_64 -mmacosx-version-min=14.0"

(cd "$WORK/libusb-1.0.30" && ./configure --prefix="$P" --disable-static --disable-dependency-tracking >/dev/null && make -j8 >/dev/null 2>&1 && make install >/dev/null)
(cd "$WORK/libmtp-1.1.23" && LIBUSB_CFLAGS="-I$P/include/libusb-1.0" LIBUSB_LIBS="-L$P/lib -lusb-1.0" \
    ./configure --prefix="$P" --disable-static --disable-mtpz --disable-doxygen --disable-dependency-tracking >/dev/null \
    && make -j8 -C src >/dev/null 2>&1 && make -C src install >/dev/null)

cp -L "$P/lib/libusb-1.0.0.dylib" "$ROOT/lib/libusb.dylib"
cp -L "$P/lib/libmtp.9.dylib" "$ROOT/lib/libmtp.dylib"
install_name_tool -id @rpath/libusb.dylib "$ROOT/lib/libusb.dylib"
install_name_tool -id @rpath/libmtp.dylib "$ROOT/lib/libmtp.dylib"
install_name_tool -change "$P/lib/libusb-1.0.0.dylib" @rpath/libusb.dylib "$ROOT/lib/libmtp.dylib"
install_name_tool -add_rpath @loader_path "$ROOT/lib/libmtp.dylib"
codesign --force -s - "$ROOT/lib/libusb.dylib" "$ROOT/lib/libmtp.dylib"
cp "$WORK/libmtp-1.1.23/src/libmtp.h" "$ROOT/include/"
cp "$WORK/libusb-1.0.30/COPYING" "$ROOT/licenses/libusb-COPYING.txt"
cp "$WORK/libmtp-1.1.23/COPYING" "$ROOT/licenses/libmtp-COPYING.txt"
echo "Bibliothèques prêtes : $ROOT/lib"
