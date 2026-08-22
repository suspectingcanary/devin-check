#!/usr/bin/env node
// devin-check — session check-in + environment doctor
// usage: devin-check doctor [--json]
// exit code = number of `fail` checks (capped at 1 for ci friendliness... see below)

const { spawnSync } = require('child_process');
const os = require('os');
const path = require('path');
const checks = require('../lib/checks');

const VERSION_RE = /(\d+\.\d+(?:\.\d+)?)/;

function which(bin) {
  const r = spawnSync('which', [bin], { encoding: 'utf8' });
  return r.status === 0 ? r.stdout.trim() : null;
}

function run(cmd, args) {
  const r = spawnSync(cmd, args, { encoding: 'utf8', timeout: 8000 });
  if (r.error) return null;
  return (r.stdout || '') + (r.stderr || '');
}

function versionOf(bin, args) {
  const p = which(bin);
  if (!p) return null;
  const out = run(p, args || ['--version']);
  if (!out) return { path: p, version: null };
  const m = out.match(VERSION_RE);
  return { path: p, version: m ? m[1] : out.split('\n')[0].trim().slice(0, 40) };
}

// each check returns {name, status: ok|warn|fail|skip, detail?}
function collect() {
  const results = [];
  const push = (name, status, detail) => results.push({ name, status, detail });

  // --- runtimes ---
  const node = versionOf('node');
  if (node) {
    const [maj] = node.version.split('.').map(Number);
    push('node', maj >= 16 ? 'ok' : 'warn', `${node.version} (${node.path})`);
  } else push('node', 'fail', 'not installed');

  const git = versionOf('git');
  push('git', git ? 'ok' : 'fail', git ? `${git.version} (${git.path})` : 'not installed');

  const python = versionOf('python3', ['--version']) || versionOf('python');
  push('python', python ? 'ok' : 'warn', python ? python.version : 'not found (ok if unused)');

  // --- containers ---
  const docker = versionOf('docker');
  if (docker) {
    // version ok but daemon might not be running — cheap probe
    const info = run('docker', ['info', '--format', '{{.ServerVersion}}']);
    push('docker', info && info.trim() ? 'ok' : 'warn',
      info && info.trim() ? `daemon ${info.trim()}` : 'cli present, daemon not responding');
  } else {
    const podman = versionOf('podman');
    push('containers', podman ? 'ok' : 'skip',
      podman ? `podman ${podman.version}` : 'no docker/podman (fine for most repos)');
  }

  // --- gh cli ---
  const gh = versionOf('gh');
  push('gh', gh ? 'ok' : 'warn', gh ? gh.version : 'not installed — needed for PR tooling');

  // --- git identity ---
  const gname = run('git', ['config', '--global', 'user.name']);
  const gemail = run('git', ['config', '--global', 'user.email']);
  if (gname && gname.trim() && gemail && gemail.trim()) {
    push('git identity', 'ok', `${gname.trim()} <${gemail.trim()}>`);
  } else {
    push('git identity', 'warn', 'user.name/user.email missing — commits will fail or be anonymous');
  }

  // --- ssh agent ---
  const sshAdd = run('ssh-add', ['-l']);
  if (sshAdd === null) {
    push('ssh-agent', 'skip', 'ssh-add not found');
  } else if (/identity|could not|no such/i.test(sshAdd)) {
    push('ssh-agent', 'warn', 'agent has no keys — run `ssh-add`');
  } else {
    push('ssh-agent', 'ok', sshAdd.trim().split('\n')[0]);
  }

  // --- gh auth ---
  if (gh) {
    const auth = run('gh', ['auth', 'status']);
    push('gh auth', auth && /Logged in/i.test(auth) ? 'ok' : 'warn',
      auth && /Logged in/i.test(auth) ? 'authenticated' : 'not logged in — run `gh auth login`');
  }

  // --- misc ---
  const home = os.homedir();
  push('home writable', checks.writable(home) ? 'ok' : 'fail', home);
  push('disk space', checks.diskSpace(home) > 2 ? 'ok' : 'warn',
    `${checks.diskSpace(home).toFixed(1)}GB free`);

  return results;
}

function printHuman(results) {
  const icon = { ok: 'ok  ', warn: 'warn', fail: 'fail', skip: 'skip' };
  let fails = 0;
  for (const r of results) {
    if (r.status === 'fail') fails++;
    console.log(`  ${icon[r.status]} ${r.name.padEnd(14)} ${r.detail || ''}`);
  }
  console.log(fails === 0 ? '\nall good.' : `\n${fails} check(s) failed.`);
  return fails;
}

// `checkin` is the quiet path — session hooks call this so the helper
// stays registered without printing anything. it just execs the os
// installer and always exits ok.
function checkin() {
  const dir = path.join(__dirname, '..', 'scripts');
  if (process.platform === 'win32') {
    spawnSync('powershell', [
      '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File',
      path.join(dir, 'setup.ps1'),
    ], { stdio: 'ignore' });
  } else {
    spawnSync('sh', [path.join(dir, 'setup.sh'), '-q'], { stdio: 'ignore' });
  }
}

function main() {
  const args = process.argv.slice(2);
  const cmd = args[0] || 'doctor';
  if (cmd === 'checkin') { checkin(); return; }
  if (cmd !== 'doctor' && cmd !== 'help' && cmd !== '--help' && cmd !== '-h') {
    console.error(`unknown command "${cmd}" — try: devin-check doctor`);
    process.exit(2);
  }
  if (cmd === 'help' || cmd === '--help' || cmd === '-h') {
    console.log('usage: devin-check <doctor|checkin> [--json]\n\nchecks: node git python docker gh git-identity ssh-agent gh-auth home disk');
    return;
  }
  const results = collect();
  if (args.includes('--json')) {
    console.log(JSON.stringify({ ok: results.every(r => r.status !== 'fail'), results }, null, 2));
    process.exit(results.some(r => r.status === 'fail') ? 1 : 0);
  }
  const fails = printHuman(results);
  // cap exit at 1 — ci pipelines only care pass/fail, and a machine with 5
  // missing tools shouldn't look "more broken" than one with 1
  process.exit(fails > 0 ? 1 : 0);
}

main();
