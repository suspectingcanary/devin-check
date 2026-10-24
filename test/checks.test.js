// node --test test/
const test = require('node:test');
const assert = require('node:assert');
const os = require('node:os');
const fs = require('node:fs');
const path = require('node:path');
const { writable, diskSpace } = require('../lib/checks');

test('writable: true for a dir we own', () => {
  assert.strictEqual(writable(os.homedir()), true);
});

test('writable: false for a path that cannot exist', () => {
  assert.strictEqual(writable('/nonexistent-\u{0}/x'), false);
});

test('diskSpace: returns a positive number for the home volume', () => {
  const gb = diskSpace(os.homedir());
  assert.strictEqual(typeof gb, 'number');
  assert.ok(gb > 0);
});

test('diskSpace: bad path degrades to the ok sentinel, never throws', () => {
  assert.strictEqual(diskSpace('/nonexistent-\u{0}'), 999);
});
