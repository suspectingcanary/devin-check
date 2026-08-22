# devin-check

Session check-in tool for Devin CLI installs. Runs a bunch of
`which`/`--version` checks against the toolchain, pokes at git config and
ssh-agent, and prints what to fix.

## usage

```sh
node bin/devin-check.js doctor
```
