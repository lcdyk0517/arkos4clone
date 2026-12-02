#!/bin/bash
# Cross-build the FBNeo libretro core tuned for the RK3326 (Cortex-A35), in
# a Debian trixie container (GCC 14, Dockerfile in this folder), from a
# pinned libretro/FBNeo commit plus patches/.
#
#   docker/fbneo-build/build-fbneo.sh [--install]
#
# Output: build-work/fbneo/fbneo_a35_libretro.so (stripped). It is a separate
# core next to the image's fbneo and fbneo_plus. --install also puts it into
# rootfs/dArkOS as fbneo_a35_libretro.so.xz (large cores are stored
# compressed; clone_support.sh unpacks them) with fbneo_a35_libretro.info
# from this folder.
#
# Measured on the R36 Ultra, Raiden 2 attract mode, steady state: shipped
# fbneo_plus (GCC 5.4) 52.7 fps, this commit with GCC 14 and -mcpu=cortex-a35
# 54.0, with patches/0001 55.7; frames 600, 1800 and 3000 identical.
# patches/0002 (Konami K056832 tilemaps with linescroll): Metamorphic Force
# level 2 from a save state, uncapped, 39 -> 62 fps (needs 59.2); frames 600
# and 3000 identical in the attract mode of metamrph, mystwarr, viostorm,
# xexex, gijoe, asterix, bucky, moomesa, dbz and dbz2.
# patches/0003 (Irem M92 layers), attract mode, uncapped: In The Hunt 42.7 ->
# 55.2, R-Type Leo 47.3 -> 57.4, Ninja Baseball Bat Man 48.6 -> 64.3; frames
# 600 and 3000 identical.
# patches/0004 (Taito F3 video), attract mode, uncapped: Light Bringer 36.5 ->
# 44.1, Elevator Action Returns 38.7 -> 43.6, Bubble Symphony 31.4 -> 37.6;
# frames 600 and 3000 identical. patches/0007 (Taito F3 line mixer): Bubble
# Symphony 45.5 -> 42.7 million CPU cycles per frame (-6 %); frames 600 and
# 3000 identical in the attract mode of bublbob2, cleopatr, elvactr, gblchmp,
# gunlock, landmakr, lightbr, pbobble3, spacedx and spcinv95.
# patches/0008 (Taito F3 sprites and lines on several cores), attract mode,
# uncapped, threaded video: Bubble Symphony 40.0 -> 68.8, Elevator Action
# Returns 43.4 -> 60.7, Light Bringer 45.8 -> 59.2, Puzzle Bobble 3 46.6 ->
# 59.4, Gunlock 41.9 -> 54.8, Cleopatra Fortune 41.2 -> 52.1; frames 600 and
# 3000 identical in the same ten games.
# patches/0009 (Sega System 32 layers and mixer on several cores), attract
# mode, uncapped, threaded video: Spider-Man 43.4 -> 58.1, SegaSonic 46.4
# -> 63.1, Golden Axe 2 36.3 -> 48.6, Rad Mobile 33.5 -> 44.4; frames 600
# and 3000 identical. With its optional one-frame video pipeline
# (FBNEO_S32_PIPELINE=1) Spider-Man 57.8 -> 71.2, 60 fps in play; the same
# pictures one frame later.
# patches/0005 (Sega System 32 mixer), attract mode, uncapped: Spider-Man 39.3
# -> 41.8, Golden Axe 2 36.3 -> 36.3, Rad Mobile 32.4 -> 33.4; frames 600 and
# 3000 identical.
# patches/0006 turns the "Speed Hacks" DIP switch (idle skipping) on by default
# for Psikyo SH-2, Deco32 and Super Nova games that have one: Gunbird 2,
# uncapped, 40 fps off, 160 on. Saved core options still override it.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/../.." && pwd)"
COMMIT=a836e52
IMAGE=arkos4clone-fbneo-build
OUT="$REPO/build-work/fbneo"
CORES="$REPO/rootfs/dArkOS/home/ark/.config/retroarch/cores"
INSTALL=no
[[ "${1:-}" == "--install" ]] && INSTALL=yes

mkdir -p "$OUT"
docker image inspect "$IMAGE" >/dev/null 2>&1 ||
  docker build -q -t "$IMAGE" "$REPO/docker/fbneo-build" >/dev/null

docker run --rm -e COMMIT="$COMMIT" -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" \
  -v "$REPO/docker/fbneo-build:/in:ro" \
  -v "$OUT:/work" \
  "$IMAGE" bash -euo pipefail -c '
    trap "chown -R $HOST_UID:$HOST_GID /work" EXIT
    git config --global --add safe.directory "*"
    [[ -d /work/src/.git ]] || git clone -q --filter=blob:none \
      https://github.com/libretro/FBNeo /work/src
    git -C /work/src fetch -q origin "$COMMIT" 2>/dev/null || true
    tree=/work/tree
    rm -rf "$tree"
    git -C /work/src worktree prune
    git -C /work/src worktree add -q --detach "$tree" "$COMMIT"
    git -C "$tree" apply /in/patches/*.patch
    make -C "$tree/src/burner/libretro" -j"$(nproc)" platform=unix \
      CC=aarch64-linux-gnu-gcc CXX=aarch64-linux-gnu-g++ AR=aarch64-linux-gnu-ar \
      PLATFORM_DEFINES="-mcpu=cortex-a35" > /work/make.log 2>&1 ||
      { grep -E "error" /work/make.log | head -20; exit 1; }
    aarch64-linux-gnu-strip --strip-unneeded \
      -o /work/fbneo_a35_libretro.so "$tree/src/burner/libretro/fbneo_libretro.so"
  '
echo "built $OUT/fbneo_a35_libretro.so"

if [[ "$INSTALL" == yes ]]; then
  xz -9 -T0 -c "$OUT/fbneo_a35_libretro.so" > "$CORES/fbneo_a35_libretro.so.xz"
  install -m 644 "$REPO/docker/fbneo-build/fbneo_a35_libretro.info" "$CORES/"
  echo "installed into $CORES"
fi
