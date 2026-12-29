# Gin

Patches that make [Wine](https://gitlab.winehq.org/wine/wine) run Roblox Studio on Wayland,
using Wine's native Wayland driver (`winewayland.drv`) rather than X11/XWayland. They are
organised as independent patchsets applied on top of a pinned upstream Wine commit.

## Layout

```
gin/
├── upstream-commit          # Wine commit/tag the patches are based on
├── patches/
│   └── <patchset-name>/
│       ├── definition       # metadata: description, dependencies, disabled flag
│       └── 0001-*.patch     # patches in `git format-patch` format, applied in order
└── scripts/
    ├── fetch-wine.sh        # clone/checkout Wine at the pinned commit
    ├── apply.sh             # apply patchsets (with dependency resolution) to a Wine tree
    └── new-patchset.sh      # scaffold a new patchset
```

## Quick start

```sh
# 1. Get a Wine source tree at the pinned commit (into ./wine by default).
#    Shallow (depth 1) by default; WINE_DEPTH=0 fetches full history.
./scripts/fetch-wine.sh

# 2. Apply every enabled patchset
./scripts/apply.sh --all ./wine

# ...or only selected patchsets (their dependencies are pulled in automatically)
./scripts/apply.sh ./wine some-patchset other-patchset

# 3. Build Wine with the Wayland driver (out of tree)
mkdir -p build && cd build && ../wine/configure --with-wayland && make -j"$(nproc)"
```

Run `./scripts/apply.sh --help` for all options (`--list`, `--dry-run`, `--no-commit`, …).

## Prebuilt builds

`.github/workflows/build.yml` builds Wine with every enabled patchset (WoW64, Wayland
driver, no X11) and packages it as a relocatable `gin-*.tar.xz`. It runs on pushes and PRs
that touch `patches/`, `scripts/` or `upstream-commit`, and can also be started by hand. Each
run uploads the tarball as an artifact; pushing a `gin-*` tag also attaches it to a GitHub
release. Extract it anywhere and run `<dir>/bin/wine`.

## Releases

Releases are tagged `gin-<wine version>-<YYYYMMDD>`, for example `gin-12.0-rc3-20261229`:

- The Wine version is `upstream-commit` without its `wine-` prefix. CI rejects a tag that doesn't
  match it.
- The date is the day of the release. Further releases on the same day append `.1`, `.2` and so on.
- Never move or reuse a published tag; make a new release instead.
- Releases based on a Wine release candidate are normal GitHub releases, not pre-releases.
- Order releases by date, not by comparing names: `sort -V` puts `12.0-*` before `12.0-rc3-*`.

To make one, wait for CI to pass on `main`, try its artifact with Studio, update
`.github/release-notes.md` if what it describes has changed, then:

```sh
git tag -a gin-12.0-rc3-20261229 -m gin-12.0-rc3-20261229
git push origin gin-12.0-rc3-20261229
```

CI names the tarball after the tag and publishes the release with `.github/release-notes.md` as
its introduction.

## Patchset definition file

Each patchset directory contains a `definition` file with `Key: value` lines:

| Key        | Meaning                                                              |
|------------|----------------------------------------------------------------------|
| `Title`    | One-line description of the patchset.                                |
| `Fixes`    | Bug/issue the patchset addresses (may appear multiple times).        |
| `Depends`  | Name of another patchset that must be applied first (repeatable).    |
| `Disabled` | `true` to skip the patchset when applying with `--all`.              |

Lines starting with `#` are comments.

## Adding a patchset

```sh
./scripts/new-patchset.sh my-fix
# commit your changes in ./wine, then export them:
git -C wine format-patch -o ../patches/my-fix <base>..HEAD
```

Patches should be generated with `git format-patch` so authorship and commit messages are
preserved when they are applied with `git am`.

## Rebasing onto a newer Wine

1. Update `upstream-commit` to the new commit or tag.
2. Run `./scripts/fetch-wine.sh` and `./scripts/apply.sh --all ./wine`.
3. Fix any patchset that fails, re-export it, and commit.

## License

This repository, including all patches, is licensed under the GNU Lesser General Public
License version 2.1 or (at your option) any later version (LGPL-2.1-or-later), the same
license as Wine; see [`LICENSE`](LICENSE).
