import test from 'node:test';
import assert from 'node:assert/strict';

import {
  isBase64Like,
  isNonEmptyString,
  isNonNegativeInteger,
  isValidHex,
  isValidId,
  isValidLinkCode,
  normalizeLinkCode,
} from '../worker/src/validation.js';

test('id validation', () => {
  assert.equal(isValidId('abcDEF123_-'), true);
  assert.equal(isValidId('short'), false);
  assert.equal(isValidId('../etc/passwd'), false);
});

test('link code validation and normalization', () => {
  assert.equal(isValidLinkCode('123456'), true);
  assert.equal(isValidLinkCode('12345'), false);
  assert.equal(normalizeLinkCode(' 12-34 56 '), '123456');
});

test('base64-like validation is bounded', () => {
  assert.equal(isBase64Like('U29tZQ=='), true);
  assert.equal(isBase64Like(''), false);
  assert.equal(isBase64Like('bad value'), false);
});

test('hex and integer validation', () => {
  assert.equal(isValidHex('a'.repeat(64), 64), true);
  assert.equal(isValidHex('xyz', 3), false);
  assert.equal(isNonNegativeInteger(0), true);
  assert.equal(isNonNegativeInteger(-1), false);
  assert.equal(isNonNegativeInteger(1.5), false);
});

test('non-empty string validation', () => {
  assert.equal(isNonEmptyString('Thiết bị'), true);
  assert.equal(isNonEmptyString('   '), false);
  assert.equal(isNonEmptyString('x'.repeat(300), 256), false);
});
