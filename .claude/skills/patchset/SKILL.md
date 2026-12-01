---
name: patchset
description: Create or change a Gin patchset (patches/<name>/). Use when adding a Wine fix, editing or splitting an existing patchset's patches, or changing its definition.
---

# Patchset

Work happens as commits in `wine/`; `patches/<name>/` is the **re-export** of those commits.

1. **Start from a clean tree** (`verify-patches` steps 1–2).
2. **Apply the patchset or its dependencies**, then record `base`, the commit the patchset's own commits sit on:
   - Existing patchset: `./scripts/apply.sh wine <name>` (dependencies follow automatically), then `base=$(git -C wine rev-parse HEAD~$(ls patches/<name>/*.patch | wc -l))`. Amend, reorder, or split its commits with `git rebase` onto `base`.
   - New patchset: `./scripts/apply.sh wine <each planned Depends: entry>` (skip if none), then `base=$(git -C wine rev-parse HEAD)`.
3. **For a new one**, scaffold it: `./scripts/new-patchset.sh <name>`. Names are kebab-case and say what they fix (`ntdll-NtQueryFoo`, `winex11-fullscreen-flicker`).
4. **Make the change** as commits in `wine/`, one logical change per commit, subjects in Wine style (`module: Imperative description.`). Add or extend conformance tests under `dlls/<module>/tests/` when the behaviour is testable on Windows.
5. **Re-export**:
   ```sh
   rm -f patches/<name>/*.patch
   git -C wine format-patch --zero-commit --no-signature -o "$PWD/patches/<name>" "$base"..HEAD
   ```
   Done when the patch count equals `git -C wine rev-list --count "$base"..HEAD`.
6. **Fill in `definition`**: a real `Title`, a `Fixes:` line per Roblox Studio symptom addressed (plus the WineHQ bug number when one exists), and a `Depends:` line for every patchset whose changes these patches touch or rely on.
7. **Verify** with the `verify-patches` skill, naming this patchset. The patchset is done only when it applies on a clean tree and builds.
