import test from 'node:test';
import assert from 'node:assert/strict';
import { SHAPES, brushOpacity, constrain, floodFill, traceShape } from '../docs/app/engine.js';

const white = (w, h) => new Uint8ClampedArray(w * h * 4).fill(255);
const pixel = (data, w, x, y) => [...data.slice((y * w + x) * 4, (y * w + x) * 4 + 4)];
const RED = [255, 0, 0, 255];

test('il secchiello riempie tutto il foglio vuoto', () => {
  const data = white(20, 10);
  assert.equal(floodFill(data, 20, 10, 3, 3, RED), true);
  assert.deepEqual(pixel(data, 20, 0, 0), RED);
  assert.deepEqual(pixel(data, 20, 19, 9), RED);
});

test('il secchiello si ferma al bordo e non gira a capo riga', () => {
  const data = white(20, 10);
  for (let y = 0; y < 10; y++) data.set([0, 0, 0, 255], (y * 20 + 10) * 4);
  floodFill(data, 20, 10, 0, 0, RED);
  assert.deepEqual(pixel(data, 20, 9, 9), RED);
  assert.deepEqual(pixel(data, 20, 11, 5), [255, 255, 255, 255]);
});

test('fuori dal foglio o stesso colore: niente', () => {
  const data = white(5, 5);
  assert.equal(floodFill(data, 5, 5, -1, 0, RED), false);
  assert.equal(floodFill(data, 5, 5, 1, 1, [255, 255, 255, 255]), false);
});

test('tutte le forme si tracciano', () => {
  assert.equal(SHAPES.length, 12);
  const ctx = new Proxy({}, { get: () => () => {} });
  for (const shape of SHAPES) traceShape(ctx, shape, { x: 0, y: 0 }, { x: 10, y: 8 });
});

test('shift: quadrato e linea orizzontale', () => {
  assert.deepEqual(constrain('rect', { x: 0, y: 0 }, { x: 30, y: 10 }), { x: 30, y: 30 });
  assert.ok(Math.abs(constrain('line', { x: 0, y: 0 }, { x: 30, y: 2 }).y) < 0.001);
});

test('pennelli trasparenti', () => {
  assert.ok(brushOpacity('highlighter') < brushOpacity('marker'));
  assert.equal(brushOpacity('round'), 1);
});
