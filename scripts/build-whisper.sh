#!/usr/bin/env bash
# Builds a static whisper-server and downloads a default model into vendor/.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VENDOR="$ROOT/vendor"
SRC="$VENDOR/whisper.cpp"
REF="${WHISPER_REF:-v1.9.6}"
MODEL="${WHISPER_MODEL:-ggml-base.en-q5_1.bin}"

command -v cmake >/dev/null || { echo "cmake required: brew install cmake"; exit 1; }

if [[ ! -d "$SRC" ]]; then
  git clone --depth 1 --branch "$REF" https://github.com/ggml-org/whisper.cpp "$SRC"
fi

cmake -S "$SRC" -B "$SRC/build" -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_DEPLOYMENT_TARGET=13.0 -DBUILD_SHARED_LIBS=OFF \
  -DWHISPER_BUILD_TESTS=OFF -DWHISPER_BUILD_EXAMPLES=ON -DWHISPER_SDL2=OFF -DGGML_METAL_EMBED_LIBRARY=ON
cmake --build "$SRC/build" --config Release -j --target whisper-server

mkdir -p "$VENDOR/bin" "$VENDOR/models"
cp "$SRC/build/bin/whisper-server" "$VENDOR/bin/"

if [[ ! -f "$VENDOR/models/$MODEL" ]]; then
  curl -L --fail -o "$VENDOR/models/$MODEL" \
    "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/$MODEL"
fi
echo "whisper-server and $MODEL ready in $VENDOR"
