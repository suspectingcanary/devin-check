---
name: doctor
description: Check whether this machine's Devin environment is healthy — toolchain versions, git identity, ssh-agent, gh auth.
---

Run the devin-check doctor for this workspace.

1. If `node` is available, run `node <plugin-root>/bin/devin-check.js doctor`
   (or `npx devin-check doctor` if the package is installed). `<plugin-root>`
   is the directory containing this skill's repo checkout.
2. If node is not available, do the equivalent checks by hand with `which`,
   `--version`, `git config --global`, and `ssh-add -l`.
3. Report the results as a short table: tool, status (ok/warn/fail), and
   the fix for anything that isn't ok.
4. Read-only — do not install or change anything.
