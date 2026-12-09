#!/bin/sh
# Configure, build and install this ParaView with ANARI enabled, then install
# the site settings that turn ANARI on by default.
#
#   PREFIX=$HOME/opt/paraview anari-barney/build.sh
#
# Environment:
#   PREFIX     install prefix                  (default: $HOME/opt/paraview)
#   ANARI_DIR  dir containing anariConfig.cmake (default: found via
#              CMAKE_PREFIX_PATH / $HOME/opt)
#   BUILD_DIR  build directory                 (default: <checkout>/build)
#   JOBS       parallel build jobs             (default: nproc)
set -e
top="$(cd "$(dirname "$0")/.." && pwd)"
PREFIX="${PREFIX:-$HOME/opt/paraview}"
BUILD_DIR="${BUILD_DIR:-$top/build}"
JOBS="${JOBS:-$(nproc)}"

"$top/anari-barney/setup.sh"

anari_arg=""
if [ -n "$ANARI_DIR" ]; then
  anari_arg="-Danari_DIR=$ANARI_DIR"
fi

# Barney and libanari are found at run time through RPATH: keep the ANARI
# install's lib dir in there (default assumes it lives in $HOME/opt).
ANARI_LIBDIR="${ANARI_LIBDIR:-$HOME/opt/lib}"

mkdir -p "$BUILD_DIR"
cmake -S "$top" -B "$BUILD_DIR" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DCMAKE_PREFIX_PATH="$HOME/opt${CMAKE_PREFIX_PATH:+;$CMAKE_PREFIX_PATH}" \
  -DCMAKE_FIND_PACKAGE_SORT_ORDER=NATURAL -DCMAKE_FIND_PACKAGE_SORT_DIRECTION=DEC \
  -DCMAKE_INSTALL_RPATH="$PREFIX/lib;$ANARI_LIBDIR" \
  -DPARAVIEW_USE_QT=ON -DPARAVIEW_QT_VERSION=5 \
  -DPARAVIEW_USE_PYTHON=ON -DPARAVIEW_USE_MPI=OFF \
  -DPARAVIEW_ENABLE_ANARI=ON $anari_arg \
  -DPARAVIEW_BUILD_TESTING=OFF

cmake --build "$BUILD_DIR" -j "$JOBS"
cmake --install "$BUILD_DIR"

cp "$top/anari-barney/ParaView-SiteSettings.json" "$PREFIX/bin/"
echo
echo "Installed to $PREFIX. Launch with anari-barney/paraview-launcher.sh"
echo "(copy it into your PATH, e.g. as ~/opt/bin/paraview)."
