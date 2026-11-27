// Logica pura (senza DOM): usata dall'app web e dai test Node.

/** Riempimento a secchiello su pixel RGBA. Ritorna true se ha cambiato qualcosa. */
export function floodFill(data, width, height, x, y, rgba, tolerance = 32) {
  if (x < 0 || y < 0 || x >= width || y >= height) return false;
  const start = (y * width + x) * 4;
  const target = [data[start], data[start + 1], data[start + 2], data[start + 3]];
  if (target.every((v, i) => v === rgba[i])) return false;

  const visited = new Uint8Array(width * height);
  const matches = (p) => {
    if (visited[p]) return false;
    const i = p * 4;
    return Math.abs(data[i] - target[0]) <= tolerance && Math.abs(data[i + 1] - target[1]) <= tolerance
      && Math.abs(data[i + 2] - target[2]) <= tolerance && Math.abs(data[i + 3] - target[3]) <= tolerance;
  };

  const stack = [y * width + x];
  while (stack.length) {
    const p = stack.pop();
    if (!matches(p)) continue;
    const row = p - (p % width);
    let left = p;
    while (left > row && matches(left - 1)) left--;
    let right = p;
    while (right < row + width - 1 && matches(right + 1)) right++;
    for (let q = left; q <= right; q++) {
      visited[q] = 1;
      data.set(rgba, q * 4);
    }
    for (const offset of [-width, width]) {
      if (left + offset < 0 || left + offset >= width * height) continue;
      let inRun = false;
      for (let q = left + offset; q <= right + offset; q++) {
        const m = matches(q);
        if (m && !inRun) stack.push(q);
        inRun = m;
      }
    }
  }
  return true;
}

// Poligono regolare o stella, normalizzato nel quadrato unitario.
function radial(points, inner) {
  const n = inner ? points * 2 : points;
  const out = Array.from({ length: n }, (_, i) => {
    const r = inner && i % 2 ? inner : 1;
    const a = -Math.PI / 2 + (i * 2 * Math.PI) / n;
    return [r * Math.cos(a), r * Math.sin(a)];
  });
  const xs = out.map((p) => p[0]);
  const ys = out.map((p) => p[1]);
  const [minX, maxX, minY, maxY] = [Math.min(...xs), Math.max(...xs), Math.min(...ys), Math.max(...ys)];
  return out.map(([x, y]) => [(x - minX) / (maxX - minX), (y - minY) / (maxY - minY)]);
}

const POLYGONS = {
  triangle: [[0.5, 0], [1, 1], [0, 1]],
  righttriangle: [[0, 0], [1, 1], [0, 1]],
  diamond: [[0.5, 0], [1, 0.5], [0.5, 1], [0, 0.5]],
  pentagon: radial(5, 0),
  hexagon: [[0.25, 0], [0.75, 0], [1, 0.5], [0.75, 1], [0.25, 1], [0, 0.5]],
  arrow: [[0, 0.3], [0.55, 0.3], [0.55, 0], [1, 0.5], [0.55, 1], [0.55, 0.7], [0, 0.7]],
  star: radial(5, 0.42),
};

export const SHAPES = ['line', 'rect', 'roundrect', 'ellipse', ...Object.keys(POLYGONS), 'heart'];

/** Traccia la forma tra due punti su un contesto 2D (senza riempire né contornare). */
export function traceShape(ctx, shape, a, b) {
  const x = Math.min(a.x, b.x);
  const y = Math.min(a.y, b.y);
  const w = Math.abs(b.x - a.x);
  const h = Math.abs(b.y - a.y);
  const at = (u, v) => [x + u * w, y + v * h];
  ctx.beginPath();
  if (shape === 'line') {
    ctx.moveTo(a.x, a.y);
    ctx.lineTo(b.x, b.y);
    return;
  }
  if (shape === 'rect') ctx.rect(x, y, w, h);
  else if (shape === 'roundrect') {
    const r = Math.min(w, h) * 0.2;
    ctx.moveTo(x + r, y);
    ctx.arcTo(x + w, y, x + w, y + h, r);
    ctx.arcTo(x + w, y + h, x, y + h, r);
    ctx.arcTo(x, y + h, x, y, r);
    ctx.arcTo(x, y, x + w, y, r);
  } else if (shape === 'ellipse') ctx.ellipse(x + w / 2, y + h / 2, w / 2, h / 2, 0, 0, Math.PI * 2);
  else if (shape === 'heart') {
    ctx.moveTo(...at(0.5, 1));
    ctx.bezierCurveTo(...at(0.15, 0.72), ...at(0, 0.52), ...at(0, 0.29));
    ctx.bezierCurveTo(...at(0, -0.06), ...at(0.4, -0.08), ...at(0.5, 0.22));
    ctx.bezierCurveTo(...at(0.6, -0.08), ...at(1, -0.06), ...at(1, 0.29));
    ctx.bezierCurveTo(...at(1, 0.52), ...at(0.85, 0.72), ...at(0.5, 1));
  } else {
    POLYGONS[shape].forEach(([u, v], i) => ctx[i ? 'lineTo' : 'moveTo'](...at(u, v)));
  }
  ctx.closePath();
}

/** Shift premuto: linee a 45°, forme con lati uguali. */
export function constrain(shape, a, b) {
  const dx = b.x - a.x;
  const dy = b.y - a.y;
  if (shape === 'line') {
    const length = Math.hypot(dx, dy);
    const angle = Math.round(Math.atan2(dy, dx) / (Math.PI / 4)) * (Math.PI / 4);
    return { x: a.x + length * Math.cos(angle), y: a.y + length * Math.sin(angle) };
  }
  const side = Math.max(Math.abs(dx), Math.abs(dy));
  return { x: a.x + (dx < 0 ? -side : side), y: a.y + (dy < 0 ? -side : side) };
}

export const brushOpacity = (brush) => ({ marker: 0.65, highlighter: 0.38 })[brush] ?? 1;

/** Un segmento di pennellata. */
export function strokeSegment(ctx, brush, a, b, color, size) {
  ctx.save();
  ctx.fillStyle = ctx.strokeStyle = color;
  if (brush === 'pencil' || brush === 'eraser') {
    // Timbri quadrati su pixel interi: bordi netti.
    const steps = Math.max(1, Math.ceil(Math.max(Math.abs(b.x - a.x), Math.abs(b.y - a.y))));
    const half = Math.floor(size / 2);
    for (let i = 0; i <= steps; i++) {
      const x = Math.floor(a.x + ((b.x - a.x) * i) / steps);
      const y = Math.floor(a.y + ((b.y - a.y) * i) / steps);
      ctx.fillRect(x - half, y - half, size, size);
    }
  } else if (brush === 'spray') {
    const radius = size * 1.5;
    for (let i = 0; i < Math.max(12, size * 2); i++) {
      const angle = Math.random() * Math.PI * 2;
      const d = Math.sqrt(Math.random()) * radius;
      ctx.fillRect(b.x + d * Math.cos(angle), b.y + d * Math.sin(angle), 1.2, 1.2);
    }
  } else if (brush === 'calligraphy') {
    const n = size * 0.5;
    ctx.lineWidth = 1.5;
    ctx.lineJoin = 'round';
    ctx.beginPath();
    ctx.moveTo(a.x - n, a.y + n);
    ctx.lineTo(a.x + n, a.y - n);
    ctx.lineTo(b.x + n, b.y - n);
    ctx.lineTo(b.x - n, b.y + n);
    ctx.closePath();
    ctx.fill();
    ctx.stroke();
  } else {
    const wide = brush === 'highlighter';
    ctx.lineWidth = wide ? size * 3 : size;
    ctx.lineCap = wide ? 'square' : 'round';
    ctx.lineJoin = 'round';
    ctx.beginPath();
    ctx.moveTo(a.x, a.y);
    ctx.lineTo(b.x + (a.x === b.x && a.y === b.y ? 0.01 : 0), b.y);
    ctx.stroke();
  }
  ctx.restore();
}
