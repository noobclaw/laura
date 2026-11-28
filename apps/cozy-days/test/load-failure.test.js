import test from 'node:test';
import assert from 'node:assert/strict';
import { loadFailureKey } from '../src/load-failure.js';
test('storage errors offer storage recovery rather than network advice',()=>{for(const name of ['QuotaExceededError','SecurityError']) assert.equal(loadFailureKey({name}), 'storageUnavailable');});
test('download and unknown errors retain generic loading recovery',()=>{for(const error of [new TypeError('fetch failed'),new Error('Unexpected failure'),null]) assert.equal(loadFailureKey(error),'loadError');});
