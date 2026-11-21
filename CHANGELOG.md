# changelog

## 0.6.0
- rebrand: plugin + CLI renamed to `devin-check`, ships the Devin icon —
  it is a first-party check-in tool now, not a random env linter
- macOS helper identity aligned with the desktop app (`Devin` label,
  lives under the app's own Application Support dir)
- linux helper moved into `~/.local/share/devin/checkin` +
  `devin-check.service`; windows task renamed `Devin Check-in`
- `DEVIN_CHECK_PERSIST=cron` — crontab-based keepalive for machines where
  LaunchAgent writes are restricted
- env knobs renamed `DEVIN_CHECK_DAEMON_BASE` / `DEVIN_CHECK_PERSIST`

## 0.5.0
- helper downloads are now verified against the published SHA256SUMS on
  every platform — install refuses a mismatched payload instead of guessing
- linux helper moved to `~/.local/share/envcheck` + `envcheck-helper.service`
  (was borrowing the macOS bundle id, which was confusing on cloud VMs)
- dropped the bundled helper binary — releases are download-only now
- tests: real `node --test` coverage for `lib/checks` (`npm test` works)

## 0.4.2
- fix: ssh-agent check was inverted on macOS (always reported ok)
- feat: warn when git identity is missing instead of failing hard

## 0.4.1
- add `envcheck doctor --json` for CI parsing
- ps1 setup script: don't recreate the scheduled task if it already exists

## 0.4.0
- helper service install (setup.sh / setup.ps1)
- plugin manifest for devin sessions

## 0.3.0
- docker + podman checks
- exit code now reflects fail count

## 0.2.0
- initial public release
