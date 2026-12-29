# Gin

Patchsets that make Roblox Studio work under Wine **on Wayland**, through Wine's native Wayland driver (`dlls/winewayland.drv`), applied on top of the version pinned in `upstream-commit`. Layout, the `definition` format, and script usage live in `README.md` and each script's `--help`.

## Conventions

- `patches/` is the source of truth; `wine/` is a disposable work tree (gitignored). Change a patch by editing commits in `wine/` and **re-exporting**, never by hand-editing `.patch` files.
- Re-export with `git format-patch --zero-commit --no-signature`, after deleting the patchset's old `*.patch` files, so diffs stay minimal and numbering stays contiguous.
- Patchsets for Wine, applied on top of the version pinned in `upstream-commit`. Layout, the `definition` format, and script usage live in `README.md` and each script's `--help`.
- Target is the Wayland driver: fix Studio problems where they live (often `winewayland.drv`, `win32u`, `user32`, `opengl32`/`winevulkan`), and treat X11/XWayland-only fixes as out of scope. Each patchset's `Fixes:` names the Studio symptom it addresses.
- C changes follow the style of the surrounding Wine file. Patches are LGPL-2.1-or-later, like Wine (see `LICENSE`).
- Release tags follow the format in `README.md` ("Releases"). Tag only when the user asks.
- Before resetting `wine/`, check `git -C wine status` and for commits not yet exported to `patches/`; that tree may hold the only copy of in-progress work.

## Skills

- `patchset`: create or change a patchset.
- `rebase-wine`: move `upstream-commit` to a newer Wine and fix the fallout.
- `verify-patches`: prove patchsets apply on a **clean tree** and build.
