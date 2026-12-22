#!/bin/bash
# Compile FFmpeg et ffprobe (licence LGPL uniquement, jamais --enable-gpl ni --enable-nonfree)
# en version universelle (arm64 + x86_64) pour macOS 12.0 et plus, avec leurs
# bibliothèques en statique pour ne dépendre d'aucune bibliothèque Homebrew.
#
# Résultat : Vendor/ffmpeg/bin/ffmpeg et Vendor/ffmpeg/bin/ffprobe (universels).
set -euo pipefail
cd "$(dirname "$0")/.."

FFMPEG_VERSION="9.1"
OGG_VERSION="1.3.6"
VORBIS_VERSION="1.3.7"
OPUS_VERSION="1.5.2"
LAME_VERSION="4.1"
VPX_VERSION="1.17.0"
ZIMG_VERSION="3.0.6"
DEPLOYMENT_TARGET="12.0"

ROOT="$(pwd)"
WORK="$ROOT/build/ffmpeg-build"
VENDOR="$ROOT/Vendor/ffmpeg"
DOWNLOADS="$WORK/downloads"
JOBS=$(sysctl -n hw.ncpu)
SDK_PATH=$(xcrun --sdk macosx --show-sdk-path)

rm -rf "$VENDOR"
mkdir -p "$DOWNLOADS" "$VENDOR/bin"

log() { echo "=== $* ==="; }

fetch() {
  local url="$1" out="$2"
  if [ ! -f "$out" ]; then
    log "Téléchargement : $url"
    curl -fL --retry 3 --retry-delay 2 -o "$out" "$url"
  fi
}

fetch "https://ffmpeg.org/releases/ffmpeg-$FFMPEG_VERSION.tar.xz" "$DOWNLOADS/ffmpeg.tar.xz"
fetch "https://github.com/xiph/ogg/archive/refs/tags/v$OGG_VERSION.tar.gz" "$DOWNLOADS/ogg.tar.gz"
fetch "https://github.com/xiph/vorbis/archive/refs/tags/v$VORBIS_VERSION.tar.gz" "$DOWNLOADS/vorbis.tar.gz"
fetch "https://github.com/xiph/opus/archive/refs/tags/v$OPUS_VERSION.tar.gz" "$DOWNLOADS/opus.tar.gz"
fetch "https://downloads.sourceforge.net/project/lame/lame/$LAME_VERSION/lame-$LAME_VERSION.tar.gz" "$DOWNLOADS/lame.tar.gz"
fetch "https://github.com/webmproject/libvpx/archive/refs/tags/v$VPX_VERSION.tar.gz" "$DOWNLOADS/libvpx.tar.gz"
fetch "https://github.com/sekrit-twc/zimg/archive/refs/tags/release-$ZIMG_VERSION.tar.gz" "$DOWNLOADS/zimg.tar.gz"

# config.guess / config.sub à jour : les copies fournies dans certaines archives
# ne reconnaissent pas toujours Apple Silicon.
fetch "https://cgit.git.savannah.gnu.org/cgit/config.git/plain/config.guess" "$DOWNLOADS/config.guess"
fetch "https://cgit.git.savannah.gnu.org/cgit/config.git/plain/config.sub" "$DOWNLOADS/config.sub"
chmod +x "$DOWNLOADS/config.guess" "$DOWNLOADS/config.sub"

refresh_config_scripts() {
  find . -name "config.guess" -exec cp "$DOWNLOADS/config.guess" {} \;
  find . -name "config.sub" -exec cp "$DOWNLOADS/config.sub" {} \;
}

for ARCH in arm64 x86_64; do
  log "Architecture $ARCH"
  PREFIX="$WORK/install-$ARCH"
  SRC="$WORK/src-$ARCH"
  rm -rf "$PREFIX" "$SRC"
  mkdir -p "$PREFIX" "$SRC"

  case "$ARCH" in
    arm64) HOST="aarch64-apple-darwin" ; VPX_TARGET="arm64-darwin20-gcc" ;;
    x86_64) HOST="x86_64-apple-darwin" ; VPX_TARGET="x86_64-darwin20-gcc" ;;
  esac

  export CC="clang -arch $ARCH"
  export CXX="clang++ -arch $ARCH"
  export CFLAGS="-arch $ARCH -mmacosx-version-min=$DEPLOYMENT_TARGET -isysroot $SDK_PATH -O2"
  export CXXFLAGS="$CFLAGS"
  export LDFLAGS="-arch $ARCH -mmacosx-version-min=$DEPLOYMENT_TARGET -isysroot $SDK_PATH"
  export PKG_CONFIG_PATH="$PREFIX/lib/pkgconfig"
  export PKG_CONFIG="pkg-config --static"

  # --- libogg ---
  log "[$ARCH] libogg $OGG_VERSION"
  tar -xzf "$DOWNLOADS/ogg.tar.gz" -C "$SRC"
  (
    cd "$SRC/ogg-$OGG_VERSION"
    refresh_config_scripts
    ./autogen.sh
    ./configure --prefix="$PREFIX" --host="$HOST" --disable-shared --enable-static
    make -j"$JOBS"
    make install
  )

  # --- libvorbis (a besoin de libogg) ---
  log "[$ARCH] libvorbis $VORBIS_VERSION"
  tar -xzf "$DOWNLOADS/vorbis.tar.gz" -C "$SRC"
  (
    cd "$SRC/vorbis-$VORBIS_VERSION"
    refresh_config_scripts
    ./autogen.sh
    ./configure --prefix="$PREFIX" --host="$HOST" --disable-shared --enable-static \
      --with-ogg="$PREFIX"
    make -j"$JOBS"
    make install
  )

  # --- opus ---
  log "[$ARCH] opus $OPUS_VERSION"
  tar -xzf "$DOWNLOADS/opus.tar.gz" -C "$SRC"
  (
    cd "$SRC/opus-$OPUS_VERSION"
    refresh_config_scripts
    ./autogen.sh
    ./configure --prefix="$PREFIX" --host="$HOST" --disable-shared --enable-static \
      --disable-doc --disable-extra-programs
    make -j"$JOBS"
    make install
  )

  # --- lame (encodeur MP3 seulement : --disable-decoder évite la dépendance à libmpg123) ---
  log "[$ARCH] lame $LAME_VERSION"
  tar -xzf "$DOWNLOADS/lame.tar.gz" -C "$SRC"
  (
    cd "$SRC/lame-$LAME_VERSION"
    refresh_config_scripts
    ./configure --prefix="$PREFIX" --host="$HOST" --disable-shared --enable-static \
      --disable-frontend --disable-decoder
    make -j"$JOBS"
    make install
  )

  # --- libvpx ---
  log "[$ARCH] libvpx $VPX_VERSION"
  tar -xzf "$DOWNLOADS/libvpx.tar.gz" -C "$SRC"
  (
    cd "$SRC/libvpx-$VPX_VERSION"
    ./configure --prefix="$PREFIX" --target="$VPX_TARGET" \
      --disable-shared --enable-static --disable-examples --disable-tools \
      --disable-docs --disable-unit-tests --enable-vp9-highbitdepth --as=nasm \
      --extra-cflags="$CFLAGS"
    make -j"$JOBS"
    make install
  )

  # --- zimg ---
  log "[$ARCH] zimg $ZIMG_VERSION"
  tar -xzf "$DOWNLOADS/zimg.tar.gz" -C "$SRC"
  (
    cd "$SRC/zimg-release-$ZIMG_VERSION"
    refresh_config_scripts
    ./autogen.sh
    ./configure --prefix="$PREFIX" --host="$HOST" --disable-shared --enable-static
    make -j"$JOBS"
    make install
  )

  # --- FFmpeg ---
  log "[$ARCH] FFmpeg $FFMPEG_VERSION"
  tar -xJf "$DOWNLOADS/ffmpeg.tar.xz" -C "$SRC"
  (
    cd "$SRC/ffmpeg-$FFMPEG_VERSION"
    export MACOSX_DEPLOYMENT_TARGET="$DEPLOYMENT_TARGET"
    ./configure \
      --prefix="$PREFIX" \
      --arch="$ARCH" \
      --target-os=darwin \
      --sysroot="$SDK_PATH" \
      --cc="$CC" --cxx="$CXX" \
      --enable-cross-compile \
      --extra-cflags="$CFLAGS -I$PREFIX/include" \
      --extra-ldflags="$LDFLAGS -L$PREFIX/lib" \
      --pkg-config-flags="--static" \
      --disable-doc --disable-ffplay --disable-network \
      --disable-shared --enable-static \
      --enable-videotoolbox --enable-audiotoolbox \
      --enable-libmp3lame --enable-libvpx --enable-libopus \
      --enable-libvorbis --enable-libzimg
    make -j"$JOBS"
    make install
  )
done

log "Fusion universelle (lipo)"
lipo -create "$WORK/install-arm64/bin/ffmpeg" "$WORK/install-x86_64/bin/ffmpeg" -output "$VENDOR/bin/ffmpeg"
lipo -create "$WORK/install-arm64/bin/ffprobe" "$WORK/install-x86_64/bin/ffprobe" -output "$VENDOR/bin/ffprobe"
chmod +x "$VENDOR/bin/ffmpeg" "$VENDOR/bin/ffprobe"

lipo -info "$VENDOR/bin/ffmpeg"
lipo -info "$VENDOR/bin/ffprobe"

log "FFmpeg et ffprobe compilés dans $VENDOR/bin"
