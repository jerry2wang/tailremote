import test from 'node:test';
import assert from 'node:assert/strict';
import { APPLE_NAV, createInputHarness } from './input-harness.mjs';
import { createFakeClock, deferred, flushMicrotasks } from './clipboard-harness.mjs';

const windows = { platform: 'Win32' };
const setup = (options = {}) => createInputHarness({
  nav: windows,
  getHost: () => ({ platform: 'macos' }),
  ...options,
});
const frames = (sent) => sent.map(({ action, code, modifiers }) => [action, code, modifiers]);

test('Windows left Ctrl becomes Command through copy, Shift shortcuts and repeats', () => {
  let copies = 0;
  const { sent, dispatchKey } = setup({ onRemoteClipboardAction: () => { copies++; } });
  const ctrl = { ctrlKey: true };
  dispatchKey('keydown', { code: 'ControlLeft', ...ctrl });
  assert.ok(dispatchKey('keydown', { code: 'KeyC', ...ctrl }).prevented);
  dispatchKey('keyup', { code: 'KeyC', ...ctrl });
  dispatchKey('keydown', { code: 'ShiftLeft', ...ctrl, shiftKey: true });
  dispatchKey('keydown', { code: 'KeyZ', ...ctrl, shiftKey: true });
  dispatchKey('keydown', { code: 'KeyZ', ...ctrl, shiftKey: true, repeat: true });
  dispatchKey('keyup', { code: 'KeyZ', ...ctrl, shiftKey: true });
  dispatchKey('keyup', { code: 'ShiftLeft', ...ctrl });
  dispatchKey('keyup', { code: 'ControlLeft' });
  assert.equal(copies, 1);
  assert.deepEqual(frames(sent), [
    ['down', 'MetaLeft', 8], ['down', 'KeyC', 8], ['up', 'KeyC', 8],
    ['down', 'ShiftLeft', 9], ['down', 'KeyZ', 9], ['down', 'KeyZ', 9],
    ['up', 'KeyZ', 9], ['up', 'ShiftLeft', 8], ['up', 'MetaLeft', 0],
  ]);
  assert.ok(sent[5].repeat);
});

test('Windows native paste waits for sync and keeps Command through queued releases', async () => {
  let pastes = 0;
  const { sent, dispatchKey, dispatchPaste } = setup({
    onBeforePaste: async (ready) => { await ready; pastes++; },
  });
  dispatchKey('keydown', { code: 'ControlLeft', ctrlKey: true });
  assert.equal(dispatchKey('keydown', { code: 'KeyV', ctrlKey: true }).prevented, false);
  dispatchPaste();
  dispatchKey('keyup', { code: 'KeyV', ctrlKey: true });
  dispatchKey('keyup', { code: 'ControlLeft' });
  await new Promise(setImmediate);
  assert.equal(pastes, 1);
  assert.deepEqual(frames(sent), [
    ['down', 'MetaLeft', 8], ['down', 'KeyV', 8], ['up', 'KeyV', 8], ['up', 'MetaLeft', 0],
  ]);
});

test('right Ctrl on Mac keeps terminal and Spaces keys without clipboard actions', () => {
  let syncs = 0;
  const sync = () => { syncs++; };
  const { sent, dispatchKey } = setup({ onBeforePaste: sync, onRemoteClipboardAction: sync });
  dispatchKey('keydown', { code: 'ControlRight', ctrlKey: true });
  for (const code of ['KeyC', 'KeyX', 'KeyV', 'ArrowLeft']) {
    assert.ok(dispatchKey('keydown', { code, ctrlKey: true }).prevented);
    dispatchKey('keyup', { code, ctrlKey: true });
  }
  dispatchKey('keyup', { code: 'ControlRight' });
  assert.equal(syncs, 0);
  assert.ok(sent.slice(0, -1).every((event) => event.modifiers === 2));
  assert.deepEqual(frames(sent).at(-1), ['up', 'ControlRight', 0]);
});

test('pointer flags distinguish both Ctrl keys and blur clears the mapping', () => {
  const { sent, dispatchKey, dispatchStage, dispatchWindow } = setup();
  dispatchKey('keydown', { code: 'ControlLeft', ctrlKey: true });
  dispatchStage('mousedown', { ctrlKey: true });
  assert.equal(sent.at(-1).modifiers, 8);
  dispatchKey('keydown', { code: 'ControlRight', ctrlKey: true });
  dispatchWindow('mouseup', { ctrlKey: true });
  assert.equal(sent.at(-1).modifiers, 10);
  dispatchKey('keyup', { code: 'ControlLeft', ctrlKey: true });
  assert.deepEqual(frames(sent).at(-1), ['up', 'MetaLeft', 2]);
  dispatchKey('keydown', { code: 'ControlLeft', ctrlKey: true });
  dispatchWindow('blur');
  assert.deepEqual(frames(sent).at(-1), ['up', 'MetaLeft', 0]);
  dispatchKey('keydown', { code: 'KeyA' });
  assert.equal(sent.at(-1).modifiers, 0);
});

test('left Win and left Ctrl share Command until both are released', () => {
  for (const first of ['ControlLeft', 'MetaLeft']) {
    const second = first === 'ControlLeft' ? 'MetaLeft' : 'ControlLeft';
    const { sent, dispatchKey } = setup();
    dispatchKey('keydown', { code: first });
    dispatchKey('keydown', { code: second });
    dispatchKey('keyup', { code: first });
    dispatchKey('keyup', { code: second });
    assert.deepEqual(frames(sent), [['down', 'MetaLeft', 8], ['up', 'MetaLeft', 0]]);
  }
});

test('other client and host pairs keep physical left Ctrl', () => {
  for (const [nav, platform] of [[windows, 'windows'], [windows, 'linux'], [APPLE_NAV, 'macos'],
    [{ platform: 'Linux x86_64' }, 'macos']]) {
    const { sent, dispatchKey } = setup({ nav, getHost: () => ({ platform }) });
    dispatchKey('keydown', { code: 'ControlLeft', ctrlKey: true });
    dispatchKey('keyup', { code: 'ControlLeft' });
    assert.deepEqual(frames(sent), [['down', 'ControlLeft', 2], ['up', 'ControlLeft', 0]]);
  }
});

test('physical Ctrl+wheel preserves the side, synthetic pinch still magnifies', () => {
  const wheel = { ctrlKey: true, deltaX: 0, deltaY: 10, deltaMode: 0 };
  for (const [code, modifiers] of [['ControlLeft', 8], ['ControlRight', 2]]) {
    const h = setup();
    h.dispatchKey('keydown', { code, ctrlKey: true });
    h.dispatchStage('wheel', wheel);
    assert.equal(h.sent.at(-1).type, 'wheel');
    assert.equal(h.sent.at(-1).modifiers, modifiers);
    h.dispatchKey('keyup', { code });
    h.dispatchStage('wheel', wheel);
    assert.equal(h.sent.at(-1).type, 'magnify');
    h.dispatchWindow('blur');
  }
});

test('slow paste releases input and never injects V into a different window', async () => {
  const clock = createFakeClock();
  try {
    const gate = deferred();
    const hints = [];
    const h = setup({ onBeforePaste: () => gate.promise, onPasteDeferred: (key) => hints.push(key) });
    h.dispatchKey('keydown', { code: 'ControlLeft', ctrlKey: true });
    h.dispatchKey('keydown', { code: 'KeyV', ctrlKey: true });
    h.dispatchPaste();
    h.dispatchKey('keyup', { code: 'KeyV', ctrlKey: true });
    h.dispatchKey('keyup', { code: 'ControlLeft' });
    h.dispatchStage('mousedown');
    h.dispatchWindow('mouseup');
    h.dispatchKey('keydown', { code: 'KeyA' });
    await clock.advance(501);
    await flushMicrotasks(20);
    assert.deepEqual(frames(h.sent.filter((e) => e.type === 'key')), [
      ['down', 'MetaLeft', 8], ['up', 'MetaLeft', 0], ['down', 'KeyA', 0],
    ]);
    assert.deepEqual(h.sent.filter((e) => e.type === 'pointer').map(e => e.action), ['down', 'up']);
    gate.resolve(true);
    await flushMicrotasks();
    assert.deepEqual(hints, ['Ctrl+V']);
    assert.ok(!h.sent.some(e => e.code === 'KeyV'));
  } finally {
    clock.restore();
  }
});

test('holding V past a sync result sends exactly one tap on success and none on failure', async () => {
  for (const ok of [true, false]) {
    const h = setup({ onBeforePaste: () => ok });
    const v = { code: 'KeyV', ctrlKey: true };
    h.dispatchKey('keydown', { code: 'ControlLeft', ctrlKey: true });
    h.dispatchKey('keydown', v);
    h.dispatchPaste();
    h.dispatchKey('keydown', { ...v, repeat: true });
    await flushMicrotasks(20);
    h.dispatchKey('keyup', { code: 'ControlLeft' });
    h.dispatchKey('keydown', { code: 'KeyV', repeat: true });
    h.dispatchKey('keyup', { code: 'KeyV' });
    assert.deepEqual(frames(h.sent.filter(e => e.code === 'KeyV')), ok
      ? [['down', 'KeyV', 8], ['up', 'KeyV', 8]] : []);
  }
});
