Gin is [Wine](https://gitlab.winehq.org/wine/wine) patched to run Roblox Studio on Wayland, using
Wine's native Wayland driver instead of X11/XWayland. This is a prebuilt, relocatable build for
x86_64 Linux.

## Running it

You need a Wayland session and a distribution at least as new as Ubuntu 24.04, which this is built
on. There is no X11 driver in this build.

1. Download and extract the `gin-*.tar.xz` below. The `.sha256` file next to it is its checksum.
2. Clone this repository and let its script create a prefix, install DXVK and install Studio:

   ```sh
   ./scripts/setup-prefix.sh --wine /path/to/extracted/gin
   ```

To use the build with a prefix or launcher of your own, point it at `bin/wine`.

## What the patches fix

- **Creator Store (WebView2):** no longer blank, frozen or scrambled, including on NVIDIA, AMD and
  hybrid Intel/NVIDIA graphics.
- **Camera:** holding right click to look around is smooth, with the cursor locked in place.
- **Docking:** panes follow the pointer when dragged, and can be docked back. Docking back a pane
  that is its own window needs a compositor with `xdg-toplevel-drag-v1`, such as KWin, or Hyprland
  with the hypr-toplevel-drag plugin.
- **Menus and dialogs:** menus open where they should, and dialogs float on tiling compositors.
- **Windows:** the compositor draws the title bar and frame, the main window tiles, and the splash
  screen keeps its size.
- **Viewport:** the Start Page no longer stays frozen over it, and device emulation stays inside
  its pane.
- **Input:** touchpads scroll, and the bottom of the window responds to the mouse.
- **Stability and speed:** fixes crashes with emoji fonts and with Studio versions that ship
  mimalloc, a hang while dragging panes, and playtests that load more slowly after each run.

Every patchset's `definition` file in `patches/` lists the exact problems it fixes.
