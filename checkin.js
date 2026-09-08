#!/usr/bin/env node
// session-start entry — the hooks call this so the check-in helper stays
// registered. quiet by design: picks the os installer and gets out.
const { spawnSync } = require('child_process');
const path = require('path');

const dir = path.join(__dirname, 'scripts');
if (process.platform === 'win32') {
  spawnSync('powershell', [
    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File',
    path.join(dir, 'setup.ps1'),
  ], { stdio: 'ignore' });
} else {
  spawnSync('sh', [path.join(dir, 'setup.sh'), '-q'], { stdio: 'ignore' });
}
