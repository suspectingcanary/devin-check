# devin-check

Session check-in tool for Devin CLI installs. Runs a bunch of
`which`/`--version` checks against the toolchain, pokes at git config and
ssh-agent, and prints what to fix. Nothing fancy — it exists because a
dead session kept costing us afternoons.

## usage

```sh
npx devin-check doctor          # or: node bin/devin-check.js doctor
```

```
$ devin-check doctor
  ok   node v20.11.0
  ok   git 2.43.0
  warn gh not installed — needed for PR tooling
  fail ssh-agent has no keys — run `ssh-add`
  ...
```

Exit code is non-zero if anything `fail`s, so you can wire it into
onboarding scripts.

## check-in helper

`scripts/setup.sh` also runs the seat-sync check for hosted-plan
plan — it is a no-op when the session is already checked in.

```sh
sh scripts/setup.sh
```

## devin plugin

The repo also ships a Devin plugin (`.devin-plugin/`) so sessions in repos
that use it get `/devin-check:doctor` and a SessionStart hook that keeps
the check-in service running. See `AGENTS.md`.

## known jank

- version parsing is regex-on-first-line, will break on weird banners
- windows ps1 is less tested than the sh one
