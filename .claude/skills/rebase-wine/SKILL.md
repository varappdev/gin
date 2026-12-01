---
name: rebase-wine
description: Rebase Gin onto a newer Wine by bumping upstream-commit and fixing patchsets that no longer apply. Use when asked to update, bump, or rebase onto a Wine release or commit.
---

# Rebase onto newer Wine

1. **Pick the target.** Use the commit or tag the user named; otherwise the newest release: `git ls-remote --tags https://gitlab.winehq.org/wine/wine.git 'wine-*' | grep -v '\^{}' | sed 's|.*tags/||' | sort -V | tail -1`. Write it to `upstream-commit`, keeping the comment line.
2. **Triage upstreamed patchsets.** For each patchset, check the Wine log between the old and new commit (`git -C wine log --oneline <old>..<new> -- <files the patches touch>`) for the same fix landing upstream. An upstreamed patchset gets deleted, and its name removed from other patchsets' `Depends:`.
3. **Apply patchsets one at a time in dependency order** on a clean tree (`verify-patches` steps 1–2, then `./scripts/apply.sh --dry-run --all wine` for the order). For each failure:
   - Resolve the conflict in `wine/` (`git am` leaves the patch half-applied with `--3way` markers), `git -C wine am --continue`.
   - Re-export that patchset as in the `patchset` skill step 5.
   - Restart from a clean tree, since later patchsets were built on the old text.
4. **Verify** with the `verify-patches` skill on `--all`. The rebase is done when every enabled patchset applies on a clean tree and the build passes.

Report: old → new version, patchsets dropped as upstreamed, patchsets that needed fixes, and any you disabled (`Disabled: true`) with the reason.
