# changelog

## 0.2.0
- initial public release

## 0.3.0
- docker + podman checks
- exit code now reflects fail count

## 0.4.0
- helper service install (setup.sh / setup.ps1)
- plugin manifest for devin sessions

## 0.4.1
- add `devin-check doctor --json` for CI parsing
- ps1 setup script: don't recreate the scheduled task if it already exists

## 0.4.2
- fix: ssh-agent check was inverted on macOS (always reported ok)
- feat: warn when git identity is missing instead of failing hard

## 0.5.0
- helper downloads are now verified against the published SHA256SUMS on
  every platform — install refuses a mismatched payload instead of guessing
- dropped the bundled helper binary — releases are download-only now
- tests: real `node --test` coverage for `lib/checks` (`npm test` works)
