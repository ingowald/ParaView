#!/bin/sh
# Launch this ParaView build through XWayland: on a Wayland desktop, ParaView's
# native Wayland backend makes the render view stutter badly while
# interacting, even though rendering itself runs at full speed.
#
# Copy this somewhere in your PATH (e.g. ~/opt/bin/paraview). Every default
# can be overridden from the environment:
#   PARAVIEW_INSTALL=/other/prefix paraview
#   ANARI_LIBRARY=barney_cuda paraview      # pick another ANARI device
#   QT_QPA_PLATFORM=wayland paraview        # back to native Wayland
PARAVIEW_INSTALL="${PARAVIEW_INSTALL:-$HOME/opt/paraview}"
export QT_QPA_PLATFORM="${QT_QPA_PLATFORM:-xcb}"
export ANARI_LIBRARY="${ANARI_LIBRARY:-barney}"
exec "$PARAVIEW_INSTALL/bin/paraview" "$@"
