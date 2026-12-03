'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { shouldNotify } = require('./alert_logic');

test('only transitions to an active alert generate notifications', () => {
  assert.equal(shouldNotify(false, true), true);
  assert.equal(shouldNotify(null, true), true);
  assert.equal(shouldNotify(true, true), false);
  assert.equal(shouldNotify(true, false), false);
});
