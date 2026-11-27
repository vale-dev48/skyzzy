import { SHAPES, brushOpacity, constrain, floodFill, strokeSegment, traceShape } from './engine.js';
import { icon } from './icons.js';

const $ = (id) => document.getElementById(id);
const stage = $('stage');
const world = $('world');
const canvas = $('canvas');
const layer = $('layer');
const floating = $('floating');
const textbox = $('textbox');
const ctx = canvas.getContext('2d', { willReadFrequently: true });
const layerCtx = layer.getContext('2d');

const MAX_SIDE = 4096; // limite sicuro anche per Safari su iPhone
const ZOOMS = [0.1, 0.25, 0.5, 0.75, 1, 1.5, 2, 3, 4, 6, 8, 12, 16];
const TOOLS = [
  ['select', 'Seleziona', 's', '#1a73e8'], ['pencil', 'Matita', 'p', '#e8710a'], ['brush', 'Pennello', 'b', '#1a73e8'],
  ['fill', 'Riempi', 'f', '#1e8e3e'], ['text', 'Testo', 't', '#5f6368'], ['eraser', 'Gomma', 'e', '#d93025'],
  ['picker', 'Contagocce', 'i', '#00897b'], ['shape', 'Forme', 'u', '#f29900'], ['zoom', 'Lente', 'z', '#5f6368'],
];
const PALETTE = [
  '#000000', '#ffffff', '#5f6368', '#bdc1c6', '#8b0000', '#f48fb1', '#e53935', '#ff8a80', '#fb8c00', '#ffcc80',
  '#fdd835', '#fff59d', '#2e7d32', '#a5d66a', '#039be5', '#81d4fa', '#1e40af', '#00897b', '#6d4c41', '#d7b899',
];

const state = {
  tool: 'brush', brush: 'round', shape: 'rect', fillMode: 'outline', size: 6,
  color1: '#1f1f1f', color2: '#ffffff', textSize: 32, bold: false, italic: false,
  scale: 1, x: 0, y: 0, name: 'Senza titolo', modified: false,
  selection: null, lifted: false, clipboard: null,
};
const undoStack = [];
const redoStack = [];

// ---- Documento -------------------------------------------------------------

function setSize(width, height) {
  for (const c of [canvas, layer]) {
    c.width = width;
    c.height = height;
  }
  world.style.width = `${width}px`;
  world.style.height = `${height}px`;
}

function blank(width, height, color = '#ffffff') {
  setSize(width, height);
  ctx.fillStyle = color;
  ctx.fillRect(0, 0, width, height);
}

const snapshot = () => ctx.getImageData(0, 0, canvas.width, canvas.height);

function pushUndo() {
  undoStack.push(snapshot());
  let bytes = undoStack.reduce((sum, s) => sum + s.data.length, 0);
  while (undoStack.length > 1 && (undoStack.length > 40 || bytes > 200e6)) bytes -= undoStack.shift().data.length;
  redoStack.length = 0;
  state.modified = true;
  refreshUi();
}

function restore(image) {
  if (image.width !== canvas.width || image.height !== canvas.height) setSize(image.width, image.height);
  ctx.putImageData(image, 0, 0);
}

function step(from, to) {
  flushText();
  deselect();
  if (!from.length) return;
  to.push(snapshot());
  restore(from.pop());
  state.modified = true;
  refreshUi();
}
const undo = () => step(undoStack, redoStack);
const redo = () => step(redoStack, undoStack);

/** Applica un'operazione che produce un nuovo foglio. */
function transform(width, height, paint) {
  flushText();
  deselect();
  const copy = document.createElement('canvas');
  copy.width = canvas.width;
  copy.height = canvas.height;
  copy.getContext('2d').drawImage(canvas, 0, 0);
  pushUndo();
  blank(width, height, state.color2);
  ctx.save();
  paint(copy);
  ctx.restore();
  refreshUi();
  render();
}

const clampSide = (v) => Math.max(1, Math.min(MAX_SIDE, Math.round(v) || 1));

function newImage(width, height) {
  discardEdits();
  blank(clampSide(width), clampSide(height));
  undoStack.length = redoStack.length = 0;
  state.name = 'Senza titolo';
  state.modified = false;
  refreshUi();
  fit();
  replay(canvas, 'fresh');
}

async function openFile(file) {
  if (!file || !file.type.startsWith('image/')) return;
  const url = URL.createObjectURL(file);
  try {
    const img = new Image();
    img.src = url;
    await img.decode();
    const ratio = Math.min(1, MAX_SIDE / Math.max(img.naturalWidth, img.naturalHeight));
    newImage(img.naturalWidth * ratio, img.naturalHeight * ratio);
    ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
    state.name = file.name;
    refreshUi();
  } catch {
    ask('Errore', '<p>Impossibile aprire questa immagine.</p>');
  } finally {
    URL.revokeObjectURL(url);
  }
}

async function save() {
  flushText();
  commitFloating();
  const name = state.name === 'Senza titolo' ? 'skyzzy.png' : state.name.replace(/\.\w+$/, '') + '.png';
  const blob = await new Promise((resolve) => canvas.toBlob(resolve, 'image/png'));
  const file = new File([blob], name, { type: 'image/png' });
  // Su telefono e tablet il foglio di condivisione permette di salvare in Foto.
  if (matchMedia('(pointer: coarse)').matches && navigator.canShare?.({ files: [file] })) {
    try {
      await navigator.share({ files: [file] });
    } catch (error) {
      if (error.name === 'AbortError') return;
      download(blob, name);
    }
  } else {
    download(blob, name);
  }
  state.modified = false;
  refreshUi();
}

function download(blob, name) {
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}

// ---- Vista -----------------------------------------------------------------

function render() {
  world.style.transform = `translate(${state.x}px, ${state.y}px) scale(${state.scale})`;
  world.style.setProperty('--scale', state.scale);
  world.classList.toggle('pixelated', state.scale >= 2);
  $('zoomReset').textContent = `${Math.round(state.scale * 100)}%`;
  const box = $('selection');
  const s = state.selection;
  box.hidden = !s;
  if (s) Object.assign(box.style, { left: `${s.x}px`, top: `${s.y}px`, width: `${s.w}px`, height: `${s.h}px` });
  if (s && state.lifted) Object.assign(floating.style, { left: `${s.x}px`, top: `${s.y}px` });
}

let fitted = true;

/** Zoom morbido solo per i comandi a pulsante: i gesti restano immediati. */
function smoothly(action) {
  world.classList.add('smooth');
  action();
  clearTimeout(smoothly.timer);
  smoothly.timer = setTimeout(() => world.classList.remove('smooth'), 300);
}

function replay(node, name) {
  node.classList.remove(name);
  void node.offsetWidth; // fa ripartire l'animazione CSS
  node.classList.add(name);
}

function fit() {
  const { clientWidth: w, clientHeight: h } = stage;
  const bottom = 56; // spazio per la barra zoom
  state.scale = Math.max(0.05, Math.min(1, (w - 24) / canvas.width, (h - bottom - 16) / canvas.height));
  state.x = (w - canvas.width * state.scale) / 2;
  state.y = Math.max(8, (h - bottom - canvas.height * state.scale) / 2);
  fitted = true;
  render();
}

/** Cambia zoom tenendo fermo il punto (cx, cy) dello stage. */
function zoomTo(scale, cx = stage.clientWidth / 2, cy = stage.clientHeight / 2) {
  const next = Math.max(0.05, Math.min(16, scale));
  state.x = cx - ((cx - state.x) / state.scale) * next;
  state.y = cy - ((cy - state.y) / state.scale) * next;
  state.scale = next;
  fitted = false;
  render();
}

function zoomStep(direction, cx, cy) {
  const next = direction > 0 ? ZOOMS.find((z) => z > state.scale + 0.001)
    : ZOOMS.findLast((z) => z < state.scale - 0.001);
  if (next) zoomTo(next, cx, cy);
}

const stagePoint = (e) => {
  const r = stage.getBoundingClientRect();
  return { x: e.clientX - r.left, y: e.clientY - r.top };
};
const imagePoint = (e) => {
  const p = stagePoint(e);
  return { x: (p.x - state.x) / state.scale, y: (p.y - state.y) / state.scale };
};

// ---- Selezione e appunti ---------------------------------------------------

function liftSelection() {
  const s = state.selection;
  if (!s || state.lifted) return;
  floating.width = s.w;
  floating.height = s.h;
  floating.getContext('2d').drawImage(canvas, s.x, s.y, s.w, s.h, 0, 0, s.w, s.h);
  pushUndo();
  ctx.fillStyle = state.color2;
  ctx.fillRect(s.x, s.y, s.w, s.h);
  state.lifted = true;
  floating.hidden = false;
}

function commitFloating() {
  if (!state.lifted) return;
  ctx.drawImage(floating, state.selection.x, state.selection.y);
  state.lifted = false;
  floating.hidden = true;
}

function deselect() {
  commitFloating();
  state.selection = null;
  render();
  refreshUi();
}

/** Abbandona testo e selezione senza fissarli (foglio nuovo). */
function discardEdits() {
  textbox.hidden = true;
  floating.hidden = true;
  state.lifted = false;
  state.selection = null;
}

function selectAll() {
  flushText();
  commitFloating();
  setTool('select');
  state.selection = { x: 0, y: 0, w: canvas.width, h: canvas.height };
  render();
  refreshUi();
}

function deleteSelection() {
  const s = state.selection;
  if (!s) return;
  if (!state.lifted) {
    pushUndo();
    ctx.fillStyle = state.color2;
    ctx.fillRect(s.x, s.y, s.w, s.h);
  }
  state.lifted = false;
  floating.hidden = true;
  deselect();
}

function copy() {
  const s = state.selection ?? { x: 0, y: 0, w: canvas.width, h: canvas.height };
  const out = document.createElement('canvas');
  out.width = s.w;
  out.height = s.h;
  if (state.lifted) out.getContext('2d').drawImage(floating, 0, 0);
  else out.getContext('2d').drawImage(canvas, s.x, s.y, s.w, s.h, 0, 0, s.w, s.h);
  state.clipboard = out;
  // Appunti di sistema quando il browser lo consente; altrimenti resta la copia interna.
  if (window.ClipboardItem && navigator.clipboard?.write) {
    const blob = new Promise((resolve) => out.toBlob(resolve, 'image/png'));
    navigator.clipboard.write([new ClipboardItem({ 'image/png': blob })]).catch(() => {});
  }
  refreshUi();
}

function cut() {
  if (!state.selection) return;
  copy();
  deleteSelection();
}

function paste(source = state.clipboard) {
  if (!source) return;
  flushText();
  setTool('select');
  deselect();
  const w = Math.min(MAX_SIDE, source.width);
  const h = Math.min(MAX_SIDE, source.height);
  if (w > canvas.width || h > canvas.height) {
    transform(Math.max(w, canvas.width), Math.max(h, canvas.height), (old) => ctx.drawImage(old, 0, 0));
  } else {
    pushUndo();
  }
  floating.width = w;
  floating.height = h;
  floating.getContext('2d').drawImage(source, 0, 0);
  floating.hidden = false;
  state.lifted = true;
  // Al centro di ciò che si vede.
  const left = Math.max(0, Math.min(canvas.width - w, Math.round(-state.x / state.scale)));
  const top = Math.max(0, Math.min(canvas.height - h, Math.round(-state.y / state.scale)));
  state.selection = { x: left, y: top, w, h };
  render();
  refreshUi();
}

function crop() {
  const s = state.selection;
  if (!s) return;
  commitFloating();
  const x = Math.max(0, s.x);
  const y = Math.max(0, s.y);
  const w = Math.min(canvas.width, s.x + s.w) - x;
  const h = Math.min(canvas.height, s.y + s.h) - y;
  if (w < 1 || h < 1) return;
  transform(w, h, (old) => ctx.drawImage(old, -x, -y));
  fit();
}

// ---- Testo -----------------------------------------------------------------

const textFont = () => `${state.italic ? 'italic ' : ''}${state.bold ? 'bold ' : ''}${state.textSize}px `
  + getComputedStyle(document.body).fontFamily;

function styleTextbox() {
  textbox.style.font = textFont();
  textbox.style.lineHeight = '1.3';
  textbox.style.color = state.color1;
  textbox.style.height = 'auto';
  textbox.style.height = `${textbox.scrollHeight}px`;
}

function startText(p) {
  const x = Math.round(p.x);
  const y = Math.round(p.y);
  textbox.value = '';
  textbox.rows = 1;
  Object.assign(textbox.style, { left: `${x}px`, top: `${y}px`, width: `${Math.max(80, Math.min(560, canvas.width - x))}px` });
  textbox.dataset.x = x;
  textbox.dataset.y = y;
  textbox.hidden = false;
  styleTextbox();
  textbox.focus({ preventScroll: true });
  refreshUi();
}

/** Va a capo come la casella: per parole, spezzando quelle troppo lunghe. */
function wrap(text, width) {
  const lines = [];
  for (const paragraph of text.split('\n')) {
    let line = '';
    for (const token of paragraph.split(/(\s+)/)) {
      if (ctx.measureText(line + token).width <= width) {
        line += token;
        continue;
      }
      if (line.trim()) lines.push(line.trimEnd());
      line = '';
      for (const char of token.trimStart()) {
        if (line && ctx.measureText(line + char).width > width) {
          lines.push(line);
          line = '';
        }
        line += char;
      }
    }
    lines.push(line);
  }
  return lines;
}

function flushText() {
  if (textbox.hidden) return;
  textbox.hidden = true;
  const text = textbox.value;
  if (text.trim()) {
    pushUndo();
    ctx.save();
    ctx.font = textFont();
    ctx.fillStyle = state.color1;
    ctx.textBaseline = 'middle';
    const lineHeight = state.textSize * 1.3;
    wrap(text, parseFloat(textbox.style.width)).forEach((line, i) => {
      ctx.fillText(line, Number(textbox.dataset.x), Number(textbox.dataset.y) + lineHeight * (i + 0.5));
    });
    ctx.restore();
  }
  refreshUi();
}

// ---- Puntatore: mouse, dito, penna -----------------------------------------

const pointers = new Map();
let drag = null;
let pinch = null;

function cancelDrag() {
  if (drag?.type === 'stroke' || drag?.type === 'shape') layerCtx.clearRect(0, 0, layer.width, layer.height);
  drag = null;
}

function startPinch() {
  const [a, b] = [...pointers.values()];
  pinch = { distance: Math.hypot(a.x - b.x, a.y - b.y) || 1, x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 };
}

function pickColor(p, secondary) {
  const x = Math.floor(p.x);
  const y = Math.floor(p.y);
  if (x < 0 || y < 0 || x >= canvas.width || y >= canvas.height) return;
  const [r, g, b] = ctx.getImageData(x, y, 1, 1).data;
  setColor(secondary ? 2 : 1, '#' + [r, g, b].map((v) => v.toString(16).padStart(2, '0')).join(''));
}

const hexToRgba = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16)).concat(255);

/** Strumenti "a tocco": agiscono al rilascio, così un pizzico non li fa scattare. */
function tap(p, e) {
  const secondary = e.button === 2;
  if (state.tool === 'fill') {
    const x = Math.floor(p.x);
    const y = Math.floor(p.y);
    if (x < 0 || y < 0 || x >= canvas.width || y >= canvas.height) return;
    const image = snapshot();
    if (!floodFill(image.data, image.width, image.height, x, y, hexToRgba(secondary ? state.color2 : state.color1))) return;
    pushUndo();
    ctx.putImageData(image, 0, 0);
  } else if (state.tool === 'text') {
    if (!textbox.hidden) flushText();
    else if (p.x >= 0 && p.y >= 0 && p.x < canvas.width && p.y < canvas.height) startText(p);
  } else if (state.tool === 'zoom') {
    const c = stagePoint(e);
    zoomStep(secondary || e.shiftKey ? -1 : 1, c.x, c.y);
  }
}

stage.addEventListener('pointerdown', (e) => {
  if (e.target === textbox || e.target.closest('.pill')) return;
  world.classList.remove('smooth');
  e.preventDefault();
  closeMenu();
  stage.setPointerCapture(e.pointerId);
  pointers.set(e.pointerId, stagePoint(e));

  // Due dita: si sposta e si ingrandisce, non si disegna.
  if (pointers.size === 2) {
    cancelDrag();
    startPinch();
    return;
  }
  if (pointers.size > 2 || pinch) return;

  const p = imagePoint(e);
  if (e.button === 1) {
    drag = { type: 'pan', last: stagePoint(e), id: e.pointerId };
    return;
  }
  const secondary = e.button === 2;
  const color = secondary ? state.color2 : state.color1;
  drag = { type: 'tap', start: p, last: p, id: e.pointerId, secondary, color };

  if (['pencil', 'brush', 'eraser'].includes(state.tool)) {
    drag.type = 'stroke';
    drag.brush = state.tool === 'brush' ? state.brush : state.tool;
    if (state.tool === 'eraser') drag.color = state.color2;
    layer.style.opacity = brushOpacity(drag.brush);
    strokeSegment(layerCtx, drag.brush, p, p, drag.color, state.size);
  } else if (state.tool === 'shape') {
    drag.type = 'shape';
    layer.style.opacity = 1;
  } else if (state.tool === 'picker') {
    drag.type = 'pick';
    pickColor(p, secondary);
  } else if (state.tool === 'select') {
    const s = state.selection;
    if (s && p.x >= s.x && p.y >= s.y && p.x < s.x + s.w && p.y < s.y + s.h) {
      drag.type = 'move';
      drag.offset = { x: p.x - s.x, y: p.y - s.y };
    } else {
      deselect();
      drag.type = 'marquee';
    }
  }
});

stage.addEventListener('pointermove', (e) => {
  const p = imagePoint(e);
  $('status').textContent = `${Math.floor(p.x)}, ${Math.floor(p.y)}   ${canvas.width} × ${canvas.height}`;
  if (!pointers.has(e.pointerId)) return;
  pointers.set(e.pointerId, stagePoint(e));

  if (pinch && pointers.size >= 2) {
    const old = pinch;
    startPinch();
    state.x += pinch.x - old.x;
    state.y += pinch.y - old.y;
    zoomTo(state.scale * (pinch.distance / old.distance), pinch.x, pinch.y);
    return;
  }
  if (!drag || drag.id !== e.pointerId) return;

  if (drag.type === 'pan') {
    const now = stagePoint(e);
    state.x += now.x - drag.last.x;
    state.y += now.y - drag.last.y;
    drag.last = now;
    fitted = false;
    render();
    return;
  }
  if (drag.type === 'stroke') {
    const events = e.getCoalescedEvents?.() ?? [];
    for (const ev of events.length ? events : [e]) {
      const q = imagePoint(ev);
      strokeSegment(layerCtx, drag.brush, drag.last, q, drag.color, state.size);
      drag.last = q;
    }
  } else if (drag.type === 'shape') {
    const end = e.shiftKey ? constrain(state.shape, drag.start, p) : p;
    drag.moved = true;
    layerCtx.clearRect(0, 0, layer.width, layer.height);
    drawShape(drag.start, end, drag.secondary);
  } else if (drag.type === 'pick') {
    pickColor(p, drag.secondary);
  } else if (drag.type === 'marquee') {
    const clamp = (v, max) => Math.max(0, Math.min(max, Math.round(v)));
    const x1 = clamp(drag.start.x, canvas.width);
    const y1 = clamp(drag.start.y, canvas.height);
    const x2 = clamp(p.x, canvas.width);
    const y2 = clamp(p.y, canvas.height);
    const w = Math.abs(x2 - x1);
    const h = Math.abs(y2 - y1);
    state.selection = w && h ? { x: Math.min(x1, x2), y: Math.min(y1, y2), w, h } : null;
    render();
  } else if (drag.type === 'move') {
    liftSelection();
    state.selection.x = Math.round(p.x - drag.offset.x);
    state.selection.y = Math.round(p.y - drag.offset.y);
    render();
  }
});

function drawShape(a, b, secondary) {
  const outline = secondary ? state.color2 : state.color1;
  const inner = secondary ? state.color1 : state.color2;
  traceShape(layerCtx, state.shape, a, b);
  const closed = state.shape !== 'line';
  if (closed && state.fillMode !== 'outline') {
    layerCtx.fillStyle = state.fillMode === 'fill' ? outline : inner;
    layerCtx.fill();
  }
  if (!closed || state.fillMode !== 'fill') {
    layerCtx.strokeStyle = outline;
    layerCtx.lineWidth = state.size;
    layerCtx.lineCap = layerCtx.lineJoin = 'round';
    layerCtx.stroke();
  }
}

function endPointer(e) {
  if (!pointers.delete(e.pointerId)) return;
  if (pinch) {
    if (!pointers.size) pinch = null;
    return;
  }
  if (!drag || drag.id !== e.pointerId) return;
  const done = drag;
  drag = null;
  if (e.type === 'pointercancel') {
    layerCtx.clearRect(0, 0, layer.width, layer.height);
    return;
  }
  if (done.type === 'stroke' || (done.type === 'shape' && done.moved)) {
    pushUndo();
    ctx.save();
    ctx.globalAlpha = Number(layer.style.opacity || 1);
    ctx.drawImage(layer, 0, 0);
    ctx.restore();
    layerCtx.clearRect(0, 0, layer.width, layer.height);
  } else if (done.type === 'tap') {
    tap(done.start, e);
  }
  refreshUi();
}
stage.addEventListener('pointerup', endPointer);
stage.addEventListener('pointercancel', endPointer);
stage.addEventListener('contextmenu', (e) => { if (e.target !== textbox) e.preventDefault(); });
stage.addEventListener('wheel', (e) => {
  e.preventDefault();
  if (e.ctrlKey || e.metaKey) {
    const c = stagePoint(e);
    zoomTo(state.scale * Math.exp(-e.deltaY * 0.002), c.x, c.y);
  } else {
    state.x -= e.shiftKey ? e.deltaY : e.deltaX;
    state.y -= e.shiftKey ? 0 : e.deltaY;
    fitted = false;
    render();
  }
}, { passive: false });

// ---- Interfaccia -----------------------------------------------------------

function el(tag, props = {}, parent) {
  const node = Object.assign(document.createElement(tag), props);
  parent?.append(node);
  return node;
}

function setTool(tool) {
  if (tool === state.tool) return;
  flushText();
  if (state.tool === 'select') deselect();
  state.tool = tool;
  refreshUi();
}

function setColor(which, value) {
  state[`color${which}`] = value;
  $(`color${which}`).value = value;
  $(`well${which}`).style.background = value;
  if (!textbox.hidden) styleTextbox();
}

function buildOptions() {
  const box = $('options');
  box.textContent = '';
  const chip = ({ name, label, title, on, disabled, run }) => {
    const b = el('button', { className: 'chip' + (on ? ' on' : ''), title, disabled: !!disabled }, box);
    b.setAttribute('aria-label', title ?? label);
    b.innerHTML = (name ? icon(name) : '') + (label ?? '');
    // pointerdown annullato: la casella di testo non perde il fuoco.
    b.addEventListener('pointerdown', (e) => e.preventDefault());
    b.addEventListener('click', run);
  };
  const choose = (key, value) => () => {
    state[key] = value;
    refreshUi();
    if (!textbox.hidden) styleTextbox();
  };
  const divider = () => el('span', { className: 'divider' }, box);

  if (state.tool === 'brush') {
    for (const [key, title] of [['round', 'Pennello tondo'], ['calligraphy', 'Calligrafico'], ['marker', 'Pennarello'],
      ['highlighter', 'Evidenziatore'], ['spray', 'Spray']]) {
      chip({ name: key, title, on: state.brush === key, run: choose('brush', key) });
    }
    divider();
  }
  if (state.tool === 'shape') {
    for (const key of SHAPES) chip({ name: key, title: key, on: state.shape === key, run: choose('shape', key) });
    divider();
    for (const [key, name, title] of [['outline', 'outline', 'Contorno'], ['fill', 'filled', 'Pieno'], ['both', 'both', 'Contorno e pieno']]) {
      chip({ name, title, on: state.fillMode === key, run: choose('fillMode', key) });
    }
    divider();
  }
  if (['pencil', 'brush', 'eraser', 'shape'].includes(state.tool)) {
    const range = el('input', { type: 'range', min: 1, max: 80, value: state.size }, box);
    range.setAttribute('aria-label', 'Spessore');
    const value = el('span', { className: 'value', textContent: `${state.size} px` }, box);
    range.addEventListener('input', () => {
      state.size = Number(range.value);
      value.textContent = `${state.size} px`;
    });
  }
  if (state.tool === 'text') {
    const resize = (delta) => () => choose('textSize', Math.max(8, Math.min(200, state.textSize + delta)))();
    chip({ name: 'minus', title: 'Più piccolo', run: resize(-4) });
    el('span', { className: 'value', textContent: `${state.textSize} px` }, box);
    chip({ name: 'plus', title: 'Più grande', run: resize(4) });
    chip({ name: 'bold', title: 'Grassetto', on: state.bold, run: choose('bold', !state.bold) });
    chip({ name: 'italic', title: 'Corsivo', on: state.italic, run: choose('italic', !state.italic) });
    if (!textbox.hidden) chip({ name: 'check', label: 'Fatto', run: flushText });
  }
  if (state.tool === 'select') {
    const none = !state.selection;
    chip({ label: 'Tutto', run: selectAll });
    chip({ name: 'copy', title: 'Copia', disabled: none, run: copy });
    chip({ name: 'cut', title: 'Taglia', disabled: none, run: cut });
    chip({ name: 'paste', title: 'Incolla', disabled: !state.clipboard, run: () => paste() });
    chip({ name: 'crop', title: 'Ritaglia', disabled: none, run: crop });
    chip({ name: 'trash', title: 'Elimina', disabled: none, run: deleteSelection });
  }
}

let optionsKey = '';
let optionsTool = '';

function refreshUi() {
  for (const b of $('tools').children) b.classList.toggle('on', b.dataset.tool === state.tool);
  $('undo').disabled = !undoStack.length;
  $('redo').disabled = !redoStack.length;
  $('filename').textContent = state.name + (state.modified ? '  •' : '');
  // Ricostruisce le opzioni solo se cambiano, per non perdere lo scorrimento.
  const key = JSON.stringify([state.tool, state.brush, state.shape, state.fillMode, state.textSize, state.bold,
    state.italic, textbox.hidden, !!state.selection, !!state.clipboard]);
  if (key !== optionsKey) {
    optionsKey = key;
    const scroll = $('options').scrollLeft;
    buildOptions();
    $('options').scrollLeft = scroll;
    // Entrata animata solo quando cambia strumento, non a ogni clic.
    $('options').classList.remove('enter');
    if (optionsTool !== state.tool) {
      optionsTool = state.tool;
      replay($('options'), 'enter');
    }
  }
}

// ---- Dialoghi e menu -------------------------------------------------------

function ask(title, body, onOk) {
  const dialog = $('dialog');
  $('dialogTitle').textContent = title;
  $('dialogBody').innerHTML = body;
  dialog.returnValue = '';
  dialog.onclose = () => { if (dialog.returnValue === 'ok') onOk?.(); };
  dialog.showModal();
}

function guard(action) {
  flushText();
  if (!state.modified) action();
  else ask('Continuare?', '<p>Le modifiche non salvate andranno perse.</p>', action);
}

const sizeFields = (w, h) => `<label>Larghezza<input type="number" id="w" min="1" max="${MAX_SIDE}" value="${w}" required></label>`
  + `<label>Altezza<input type="number" id="h" min="1" max="${MAX_SIDE}" value="${h}" required></label>`;

function newDialog() {
  const portrait = stage.clientHeight > stage.clientWidth;
  ask('Nuova immagine', sizeFields(portrait ? 800 : 1100, portrait ? 1100 : 640),
    () => newImage(Number($('w').value), Number($('h').value)));
}

function sizeDialog(scaling) {
  const ratio = canvas.width / canvas.height;
  ask(scaling ? 'Ridimensiona immagine' : 'Dimensioni foglio',
    sizeFields(canvas.width, canvas.height)
      + (scaling ? '<label class="check"><input type="checkbox" id="keep" checked> Mantieni proporzioni</label>' : ''),
    () => {
      const w = clampSide(Number($('w').value));
      const h = clampSide(Number($('h').value));
      transform(w, h, (old) => (scaling ? ctx.drawImage(old, 0, 0, w, h) : ctx.drawImage(old, 0, 0)));
      fit();
    });
  if (!scaling) return;
  $('w').oninput = () => { if ($('keep').checked) $('h').value = Math.max(1, Math.round($('w').value / ratio)); };
  $('h').oninput = () => { if ($('keep').checked) $('w').value = Math.max(1, Math.round($('h').value * ratio)); };
}

function rotate(direction) {
  transform(canvas.height, canvas.width, (old) => {
    ctx.translate(canvas.width / 2, canvas.height / 2);
    ctx.rotate((direction * Math.PI) / 2);
    ctx.drawImage(old, -old.width / 2, -old.height / 2);
  });
  fit();
}

function flip(horizontal) {
  transform(canvas.width, canvas.height, (old) => {
    ctx.translate(horizontal ? old.width : 0, horizontal ? 0 : old.height);
    ctx.scale(horizontal ? -1 : 1, horizontal ? 1 : -1);
    ctx.drawImage(old, 0, 0);
  });
}

function invert() {
  flushText();
  deselect();
  pushUndo();
  const image = snapshot();
  for (let i = 0; i < image.data.length; i += 4) {
    for (let c = 0; c < 3; c++) image.data[i + c] = 255 - image.data[i + c];
  }
  ctx.putImageData(image, 0, 0);
}

const MENUS = {
  file: ['File', [
    ['Nuovo…', '', () => guard(newDialog)],
    ['Apri…', 'Ctrl+O', () => guard(() => $('openfile').click())],
    ['Salva PNG', 'Ctrl+S', save],
  ]],
  edit: ['Modifica', [
    ['Annulla', 'Ctrl+Z', undo], ['Ripeti', 'Ctrl+Y', redo], ['Taglia', 'Ctrl+X', cut], ['Copia', 'Ctrl+C', copy],
    ['Incolla', 'Ctrl+V', () => paste()], ['Seleziona tutto', 'Ctrl+A', selectAll], ['Elimina selezione', 'Canc', deleteSelection],
  ]],
  image: ['Immagine', [
    ['Ridimensiona…', '', () => sizeDialog(true)], ['Dimensioni foglio…', '', () => sizeDialog(false)],
    ['Ritaglia sulla selezione', '', crop], ['Ruota a destra', '', () => rotate(1)], ['Ruota a sinistra', '', () => rotate(-1)],
    ['Rifletti in orizzontale', '', () => flip(true)], ['Rifletti in verticale', '', () => flip(false)],
    ['Inverti colori', '', invert],
    ['Cancella tutto', '', () => { transform(canvas.width, canvas.height, () => {}); }],
  ]],
  view: ['Visualizza', [
    ['Ingrandisci', '', () => zoomStep(1)], ['Riduci', '', () => zoomStep(-1)],
    ['Dimensioni reali', '', () => zoomTo(1)], ['Adatta allo schermo', '', fit],
  ]],
};

let openMenuName = null;

function closeMenu() {
  $('menu').hidden = true;
  openMenuName = null;
}

function toggleMenu(name, button) {
  if (openMenuName === name) return closeMenu();
  const menu = $('menu');
  menu.textContent = '';
  for (const key of name === 'all' ? Object.keys(MENUS) : [name]) {
    const [title, items] = MENUS[key];
    if (name === 'all') el('h3', { textContent: title }, menu);
    for (const [label, hint, run] of items) {
      const item = el('button', {}, menu);
      el('span', { textContent: label }, item);
      if (name !== 'all') el('small', { textContent: hint }, item);
      item.addEventListener('click', () => {
        closeMenu();
        flushText();
        run();
        refreshUi();
      });
    }
  }
  menu.hidden = false;
  openMenuName = name;
  const r = button.getBoundingClientRect();
  menu.style.top = `${r.bottom + 6}px`;
  menu.style.maxHeight = `${window.innerHeight - r.bottom - 16}px`;
  menu.style.left = `${Math.max(8, Math.min(r.left, window.innerWidth - menu.offsetWidth - 8))}px`;
}

// ---- Avvio -----------------------------------------------------------------

for (const node of document.querySelectorAll('[data-icon]')) node.innerHTML = icon(node.dataset.icon);

for (const [tool, label, key, tint] of TOOLS) {
  const b = el('button', { className: 'tool', title: `${label} (${key.toUpperCase()})`, innerHTML: icon(tool) }, $('tools'));
  b.dataset.tool = tool;
  b.setAttribute('aria-label', label);
  b.style.setProperty('--tint', tint);
  b.style.color = tint;
  b.addEventListener('click', () => setTool(tool));
}

for (const color of PALETTE) {
  const b = el('button', { title: color }, $('palette'));
  b.style.background = color;
  b.addEventListener('click', () => setColor(1, color));
  b.addEventListener('contextmenu', (e) => {
    e.preventDefault();
    setColor(2, color);
  });
}

for (const which of [1, 2]) {
  $(`color${which}`).addEventListener('input', (e) => setColor(which, e.target.value));
  setColor(which, state[`color${which}`]);
}

for (const b of document.querySelectorAll('[data-menu]')) {
  b.addEventListener('click', () => toggleMenu(b.dataset.menu, b));
}
document.addEventListener('pointerdown', (e) => {
  if (!e.target.closest('#menu, [data-menu]')) closeMenu();
});

$('dialogCancel').addEventListener('click', () => $('dialog').close('cancel'));
$('undo').addEventListener('click', undo);
$('redo').addEventListener('click', redo);
$('save').addEventListener('click', save);
$('zoomIn').addEventListener('click', () => smoothly(() => zoomStep(1)));
$('zoomOut').addEventListener('click', () => smoothly(() => zoomStep(-1)));
$('zoomReset').addEventListener('click', () => smoothly(() => zoomTo(1)));
$('zoomFit').addEventListener('click', () => smoothly(fit));
textbox.addEventListener('input', styleTextbox);
$('openfile').addEventListener('change', (e) => {
  openFile(e.target.files[0]);
  e.target.value = '';
});

document.addEventListener('keydown', (e) => {
  if ($('dialog').open) return;
  if (!textbox.hidden) {
    if (e.key === 'Escape') {
      textbox.hidden = true;
      refreshUi();
    } else if (e.key === 'Enter' && (e.ctrlKey || e.metaKey)) flushText();
    return;
  }
  const key = e.key.toLowerCase();
  if (e.ctrlKey || e.metaKey) {
    // Ctrl+V è gestito dall'evento "paste".
    const actions = {
      z: e.shiftKey ? redo : undo, y: redo, s: save, a: selectAll, c: copy, x: cut,
      o: () => guard(() => $('openfile').click()),
    };
    if (!actions[key]) return;
    e.preventDefault();
    actions[key]();
  } else if (key === 'delete' || key === 'backspace') deleteSelection();
  else if (key === 'escape') {
    closeMenu();
    deselect();
  } else if (key === '[' || key === ']') {
    state.size = Math.max(1, Math.min(80, state.size + (key === ']' ? 1 : -1)));
    optionsKey = '';
    refreshUi();
  } else if (key === 'x') {
    const first = state.color1;
    setColor(1, state.color2);
    setColor(2, first);
  } else {
    const tool = TOOLS.find((t) => t[2] === key);
    if (tool) setTool(tool[0]);
  }
});

document.addEventListener('paste', async (e) => {
  if (!textbox.hidden || $('dialog').open) return;
  const file = [...e.clipboardData.files].find((f) => f.type.startsWith('image/'));
  e.preventDefault();
  paste(file ? await createImageBitmap(file) : state.clipboard);
});
document.addEventListener('dragover', (e) => e.preventDefault());
document.addEventListener('drop', (e) => {
  e.preventDefault();
  const file = e.dataTransfer.files[0];
  if (file) guard(() => openFile(file));
});
window.addEventListener('beforeunload', (e) => { if (state.modified) e.preventDefault(); });

new ResizeObserver(() => (fitted ? fit() : render())).observe(stage);

// Foglio iniziale adatto allo schermo: verticale su telefono.
const portrait = window.innerHeight > window.innerWidth;
blank(portrait ? 800 : 1100, portrait ? 1100 : 640);
refreshUi();
fit();
$('status').textContent = `${canvas.width} × ${canvas.height}`;
