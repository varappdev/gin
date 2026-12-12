---
name: verify-patches
description: Verify Gin patchsets apply on a clean Wine tree, build with the Wayland driver, and pass tests. Use after creating, changing, or rebasing a patchset, or when asked whether patches still apply.
---

# Verify patches

A **clean tree** is `wine/` reset to exactly `upstream-commit` with nothing else applied. Verification always starts from one, because a tree that already carries patches hides conflicts.

1. **Protect work in progress.** Run `git -C wine status --short` and `git -C wine log --oneline $(grep -v '^#' upstream-commit)..HEAD`. If anything is uncommitted, or a listed commit is missing from `patches/`, stop and ask the user before continuing.
2. **Reset to a clean tree.** `git -C wine am --abort 2>/dev/null; git -C wine reset --hard && git -C wine clean -fdx && ./scripts/fetch-wine.sh`. Done when `git -C wine describe --tags` matches `upstream-commit`.
3. **Apply.** `./scripts/apply.sh --no-commit --all wine`, or name the patchsets under test (dependencies follow automatically). Done when the script prints `Done.`; on failure, report the patchset and patch that broke. `--no-commit` applies like CI does, with `git apply` and no 3-way merge: the default `git am --3way` succeeds on patches whose context is stale, so a patch that only applies that way needs re-exporting. Then reset to a clean tree again and apply without `--no-commit`, so the build and tests run on commits.
4. **Build**, when any patch touches code. Build out of tree so `wine/` stays clean:
   ```sh
   mkdir -p build && cd build && ../wine/configure --enable-archs=x86_64,i386 --with-wayland && make -j"$(nproc)"
   ```
   `--with-wayland` makes configure fail rather than silently skip `winewayland.drv`; if it or anything else fails on missing dependencies, report them rather than dropping the flag. Done when `make` exits 0 with no new warnings in touched files.
5. **Test** every module the patches touch: `make -C build dlls/<module>/tests/test` for each `dlls/<module>` in the patches' diffstat. Done when every touched module with a `tests/` dir has run.

6. **Run Roblox Studio on the Wayland driver**, when the patches change runtime behaviour and a Wayland session is available (`$WAYLAND_DISPLAY` set). Force the driver so XWayland cannot mask a failure:
   ```sh
   export WINEPREFIX="$PWD/prefix"
   ./build/wine reg add 'HKCU\Software\Wine\Drivers' /v Graphics /d wayland /f
   DISPLAY= ./build/wine "<path to RobloxStudioBeta.exe>"
   ```
   Done when the symptom each patchset's `Fixes:` names is gone. With no Wayland session, or no Studio install in the prefix, hand this step to the user with the exact commands.

Report: patchsets applied, build result, per-module test outcome, and the Studio run result. Every step's result is in the report, including the ones skipped and why.
