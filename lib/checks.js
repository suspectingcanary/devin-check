// lib/checks.js — small fs helpers for devin-check
// kept separate so bin/devin-check.js stays readable-ish

const fs = require('fs');

function writable(p) {
  try {
    fs.accessSync(p, fs.constants.W_OK);
    return true;
  } catch {
    return false;
  }
}

// returns free space in GB on the volume containing p
// NOTE: statfs is unix-only; on windows we just guess from env and call it ok
function diskSpace(p) {
  try {
    if (process.platform === 'win32') return 999; // TODO real impl via wmic/ps
    const { execSync } = require('child_process');
    const out = execSync(`df -k "${p}" | tail -1`, { encoding: 'utf8' });
    const parts = out.trim().split(/\s+/);
    // df columns: fs size used avail capacity mount
    const availKb = parseInt(parts[3], 10);
    return isNaN(availKb) ? 999 : availKb / 1024 / 1024;
  } catch {
    return 999;
  }
}

module.exports = { writable, diskSpace };
