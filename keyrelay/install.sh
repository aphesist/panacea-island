#!/bin/bash
# Builds KeyRelay (typing into the island with Keep focus on) and installs it, with
# IslandKeys.qml, into ~/.local/lib/panacea-keys. No root. Needs cmake, qt6-base,
# qt6-declarative, libxkbcommon (all there on a Panacea install).
set -e
cd "$(dirname "$0")"
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release >/dev/null
cmake --build build -j"$(nproc)"
DST="$HOME/.local/lib/panacea-keys"
mkdir -p "$DST/PanaceaKeys"
install -m644 build/PanaceaKeys/qmldir build/PanaceaKeys/panaceakeys.qmltypes "$DST/PanaceaKeys/"
install -m755 build/PanaceaKeys/libpanaceakeys.so "$DST/PanaceaKeys/"
install -m644 IslandKeys.qml "$DST/"
install -m644 ../hypr/custom/island-type.lua "$HOME/.config/hypr/custom/island-type.lua" 2>/dev/null || true
echo "installed to $DST"
