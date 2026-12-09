# ParaView 6.2.1 with ANARI + Barney

This repository's `master` is ParaView v6.2.1 with ANARI enabled and
a few fixes so it works well with [Barney](https://github.com/ingowald/barney)
as the ANARI device:

- ANARI is **on by default** in every render view (site settings file).
- The default ANARI device is **Barney** (when `ANARI_LIBRARY` is not set).
- The image **keeps refining while the camera and scene are still**
  (progressive accumulation).
- Frame time no longer grows with window size (depth-upload fix in VTK).
- Builds against the current ANARI SDK (light-extension fix in VTK).
- **No LOD decimation** while interacting, unless you turn it on.

## Build on a new machine

Requirements:
- the ANARI SDK and Barney installed, e.g. into `~/opt`
- Qt5 development packages, Python 3 headers, ninja and cmake

On Ubuntu:
`qtbase5-dev qttools5-dev qttools5-dev-tools libqt5svg5-dev libqt5x11extras5-dev qtxmlpatterns5-dev-tools python3-dev ninja-build libxcursor-dev`

```sh
git clone git@github.com:ingowald/paraview.git
cd paraview
PREFIX=$HOME/opt/paraview anari-barney/build.sh     # full ParaView build: takes a while
cp anari-barney/paraview-launcher.sh ~/opt/bin/paraview
```

`build.sh` does the following:
1. Runs `setup.sh` to check out the submodules and apply the VTK patches.
2. Configures, builds and installs.
3. Copies `ParaView-SiteSettings.json` next to the installed binaries.

Options are passed as environment variables; see the top of `build.sh`:
- `PREFIX`: install prefix
- `ANARI_DIR`: directory containing `anariConfig.cmake`
- `ANARI_LIBDIR`: where `libanari` and the Barney libraries live
- `BUILD_DIR`: build directory
- `JOBS`: parallel build jobs

### Why the VTK changes are patch files

The ParaView changes are ordinary commits on this branch. The two VTK changes
can't be: VTK is a git submodule, and a modified submodule commit would have
to live in a VTK fork. So they are kept in `vtk-patches/`, and `setup.sh`
applies them to the `VTK/` checkout. `setup.sh` is safe to run again (it
skips patches that are already applied). Run it again after any
`git submodule update`, which resets VTK to the unpatched commit.

## Running it: launcher script and Wayland (`xcb`)

Start ParaView with `paraview-launcher.sh`, copied into your PATH (for example
as `~/opt/bin/paraview`). It does two things:

1. **It sets `QT_QPA_PLATFORM=xcb`**, which makes ParaView run through
   XWayland instead of as a native Wayland client. On a Wayland desktop, the
   native backend made the render view stutter badly while dragging the
   mouse: well under one visible update per second. Rendering itself was not
   the bottleneck. In a simulated drag, the same view completed ~58 frames
   per second in both plain OpenGL and ANARI/Barney. Through XWayland it is
   smooth. ParaView itself prints a warning that it is "not fully tested on
   Wayland".
2. **It sets `ANARI_LIBRARY=barney`.** This build already falls back to Barney
   when the variable is unset, so this mainly documents the choice.

Both are only defaults:
```sh
ANARI_LIBRARY=barney_cuda paraview      # another ANARI device (helide, barney_optix, ...)
QT_QPA_PLATFORM=wayland paraview        # native Wayland again
PARAVIEW_INSTALL=/some/prefix paraview  # different install location
```

On X11 desktops, the `xcb` setting is a no-op.

## What the changes do

### Progressive accumulation (ParaView commit)

Barney accumulates samples across frames as long as nothing changes. ParaView
never re-rendered an idle view, though, so the image stayed at the noisy first
frame. Now:

- **New view property "ANARI Accumulation Frames"** (`ANARIAccumulationFrames`
  in Python), default 1024, which matches Barney's default `sampleLimit`. Set
  it to 1 to disable accumulation. It appears in the view's properties when
  ANARI is enabled; you may need the gear icon (advanced properties) to see it.
- **While the view is idle**, it keeps re-rendering until that many frames
  have been accumulated. This uses the GUI's existing refinement timer, the
  one OSPRay uses, but doesn't require the "Enable Streaming" setting.
- **During mouse interaction** the loop pauses, and it restarts when the
  mouse is released.
- **Any render that isn't part of the refinement** restarts the count:
  interaction, changing a filter, or a screenshot.
- **Limitation:** only tested with a local (builtin) session. In
  client/server mode the frame counter lives on the client.

### Barney as default device (ParaView commit)

When ANARI is enabled and `ANARI_LIBRARY` isn't set, ParaView loaded `helide`.
It now loads `barney`. If `ANARI_LIBRARY` is set, it still takes priority.

### LOD decimation off by default (ParaView commit)

Stock ParaView swaps in decimated geometry during interaction whenever the
data exceeds the "LOD Threshold" (20 MB). There was no way to switch that off
other than raising the threshold. Now there is a setting **Enable LOD**
(Settings > Render View > Interactive Rendering Options; `EnableLOD` on
`RenderViewSettings` in Python). It defaults to off, and while it is off the
render view always renders full-resolution geometry, whatever the threshold.
Turning it on restores the stock behavior, with "LOD Threshold" and the other
LOD settings working as before.

### ANARI on by default (`ParaView-SiteSettings.json`)

The file sets `EnableANARI: 1` for render views. ParaView reads it from next
to its executables, so it only affects this install. Your personal settings
take priority over it. You can still switch ANARI off per view
("Enable Rendering with ANARI", under advanced properties).

### VTK: upload depth as R32F (`vtk-patches/vtk-0002-...`)

Every frame, `vtkAnariPass` uploaded the device's depth buffer into an OpenGL
*depth* texture. The NVIDIA driver converts that data on the CPU, which took
about 89% of the frame time. The shader only reads `.r` from that texture to
write `gl_FragDepth`, so a plain single-channel float texture gives the same
result. Measured with Barney on an RTX 5070:

| Image size | Before | After |
|---|---|---|
| 1024×768 | 36 ms | 17 ms |
| 2048×1536 | 142 ms | 17 ms |

17 ms is ParaView's frame time for plain OpenGL in the same setup. This fix
isn't specific to Barney; it applies to every ANARI device.

### VTK: ANARI light extensions (`vtk-patches/vtk-0001-...`)

The current ANARI spec dropped `KHR_AREA_LIGHTS`, so VTK 9.7.2 no longer
compiles against current ANARI SDKs. Light `radius` and `angularDiameter` are
now gated on `KHR_LIGHT_POINT` and `KHR_LIGHT_DIRECTIONAL`, and `visible` on
`KHR_LIGHT_PRIMARY_VISIBILITY`. The resulting runtime warning still reads
"doesn't support KHR_AREA_LIGHTS::visible". It's harmless: Barney simply
doesn't advertise light visibility.

## History of this repository

Until December 2026, `master` held earlier ANARI work based on ParaView master
from October 2025. That state, including the commit that forces IceT to
always composite the full screen for the ANARI backend, is preserved on the
branch `old-master-2025-10`.
