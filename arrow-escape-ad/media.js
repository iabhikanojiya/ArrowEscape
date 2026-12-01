// The five microgame media. Each draw(g, lt, sg) paints a full 1080×1920 game frame at local time lt.
import { mulberry, clamp, lerp, eo, eio } from '/core/lib.js';
import { board, stateAt, body, tapPoint, KNOT, CRAYON, PIXEL, RISO } from './board.js';
import { P, K, setCtx, part, rrect, circ, poly, line } from './toon.js';
const W = 1080, H = 1920, TAU = Math.PI * 2;
const mk = (w = W, h = H) => { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; };

// ───────── shared: arrowhead, the host's glove, fuse ─────────
function headPts(pts, h, w) {
  const n = pts.length, T = pts[n - 1];
  let a = pts[n - 2] || [T[0] - 1, T[1]];
  for (let i = n - 2; i >= 0; i--) { if (Math.hypot(T[0] - pts[i][0], T[1] - pts[i][1]) > .5) { a = pts[i]; break; } }
  const L = Math.hypot(T[0] - a[0], T[1] - a[1]) || 1, d = [(T[0] - a[0]) / L, (T[1] - a[1]) / L], nn = [-d[1], d[0]];
  const b = [T[0] - d[0] * h, T[1] - d[1] * h];
  return { tri: [T, [b[0] + nn[0] * w, b[1] + nn[1] * w], [b[0] - nn[0] * w, b[1] - nn[1] * w]], d, base: b };
}
// body trimmed so the round cap never pokes past the arrowhead
function trimHead(pts, cut) {
  const out = pts.map(p => [...p]); let left = cut;
  while (out.length > 1 && left > 0) {
    const n = out.length, a = out[n - 2], b = out[n - 1], L = Math.hypot(b[0] - a[0], b[1] - a[1]);
    if (L > left) { const u = (L - left) / L; out[n - 1] = [a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u]; left = 0; }
    else { out.pop(); left -= L; }
  }
  return out;
}
const pathOf = (g, pts) => { g.beginPath(); g.moveTo(pts[0][0], pts[0][1]); for (let i = 1; i < pts.length; i++) g.lineTo(pts[i][0], pts[i][1]); };

// The host's white glove, fingertip at (x, y), pointing up-left. press 0..1 squashes the finger.
export function glove(g, x, y, s = 1, o = {}) {
  const press = o.press || 0, rot = o.rot ?? -.5;
  g.save(); setCtx(g); g.translate(x, y); g.rotate(rot); g.scale(s, s * (1 - press * .12)); K.s = s;
  const gl = '#ffffff', glD = '#cfd6ee';
  part(rrect(-24, 0, 48, 175, 24), gl, glD, { sh: 7 });                 // index finger
  part(rrect(-40, 130, 170, 150, 60), gl, glD, { sh: 9 });             // palm
  for (let i = 0; i < 3; i++) part(rrect(22 + i * 34, 112 - i * 4, 40, 70, 20), gl, glD, { sh: 6 }); // curled fingers
  part(rrect(-78, 168, 80, 46, 23), gl, glD, { sh: 6 });              // thumb
  part(rrect(-22, 260, 160, 70, 18), o.cuff || P.blue, P.blueD, { sh: 7 }); // cuff
  line([[-6, 285], [120, 285]], 6, 'rgba(255,255,255,.7)');
  for (const yy of [215, 238]) line([[30, yy], [100, yy]], 5, glD);
  g.restore(); K.s = 1;
}
// glove approach/press/retract around a tap at local time tk; returns null when off screen
export function gloveAt(lt, tk, tx, ty, o = {}) {
  const a = lt - tk, hv = o.hover || 0;
  if (hv && a < 0) {     // come in, hover and hesitate over the target, then press
    const hx = tx + 70, hy = ty + 95;
    if (a < -hv - .3) return null;
    if (a < -hv) { const u = eo((a + hv + .3) / .3); return { x: hx + 450 * (1 - u), y: hy + 500 * (1 - u), press: 0 }; }
    if (a < -.14) { const w = Math.sin((a + hv) * 7) * 6; return { x: hx + w, y: hy + w, press: 0 }; }
    const u = eio(clamp((a + .14) / .12)), w = Math.sin((-.14 + hv) * 7) * 6;
    return { x: lerp(hx + w, tx, u), y: lerp(hy + w, ty, u), press: a > -.03 ? 1 : 0 };
  }
  if (a < -.32 || a > .3) return null;
  const off = a < 0 ? (1 - eo(clamp((a + .32) / .28))) : eo(clamp((a - .08) / .22));
  const dist = 520 * off, ang = o.from ?? .9;
  return { x: tx + Math.cos(ang) * dist, y: ty + Math.sin(ang) * dist, press: a > -.04 && a < .1 ? 1 : 0 };
}
export function tapRing(g, lt, tk, x, y, col = '#ffffff') {
  const a = lt - tk; if (a < 0 || a > .35) return;
  const u = a / .35; g.save(); g.globalAlpha = 1 - u; g.strokeStyle = col; g.lineWidth = 10 * (1 - u) + 2;
  g.beginPath(); g.arc(x, y, 30 + 90 * eo(u), 0, TAU); g.stroke(); g.restore();
}

// Fuse timer: one knot per beat, the spark passes each knot on the beat.
export function fuse(g, p, beats, t, o = {}) {
  const x0 = 110, x1 = 970, y = o.y ?? 1840, X = u => lerp(x0, x1, u), Y = u => y + Math.sin(u * 18) * 3;
  g.save(); g.lineCap = 'round';
  const path = (a, b) => { g.beginPath(); g.moveTo(X(a), Y(a)); for (let u = a; u <= b + 1e-4; u += .004) g.lineTo(X(u), Y(u)); };
  if (p < 1) { path(clamp(p), 1); g.strokeStyle = P.ink; g.lineWidth = 20; g.stroke(); g.strokeStyle = '#e8c17a'; g.lineWidth = 11; g.stroke(); }
  for (let i = 1; i < beats; i++) { const u = i / beats; if (u < p) continue; g.fillStyle = P.ink; g.beginPath(); g.arc(X(u), Y(u), 13, 0, TAU); g.fill(); g.fillStyle = '#c98f3c'; g.beginPath(); g.arc(X(u), Y(u), 8, 0, TAU); g.fill(); }
  if (p > 0 && p < 1) {
    const r = mulberry(Math.floor(t * 24) + 7), sx = X(p), sy = Y(p);
    for (let i = 0; i < 9; i++) { const a = r() * TAU, l = 14 + r() * 24; g.strokeStyle = i % 3 ? '#ffe45c' : '#fff'; g.lineWidth = 3.5; g.beginPath(); g.moveTo(sx + Math.cos(a) * 6, sy + Math.sin(a) * 6); g.lineTo(sx + Math.cos(a) * l, sy + Math.sin(a) * l); g.stroke(); }
    g.fillStyle = '#fff6c0'; g.beginPath(); g.arc(sx, sy, 10, 0, TAU); g.fill(); g.fillStyle = '#ff9a1a'; g.beginPath(); g.arc(sx, sy, 5, 0, TAU); g.fill();
  }
  g.restore();
}

// Common: run the board at local time lt (quantised to the medium's character frame rate)
function arrowsAt(B, lt) { return B.arrows.map(a => ({ a, st: stateAt(a, lt) })).filter(o => !o.st.gone); }
const q = (lt, fps) => fps ? Math.floor(lt * fps + 1e-6) / fps : lt;

// ───────── 1. The app's own look (hook) ─────────
const APPCOL = { blue: '#2E8BFF', red: '#FF3B3B', green: '#2DBE4B', navy: '#111735', yellow: '#F5B93F', purple: '#7B5CF0', orange: '#FF8A1C' };
function drawApp(g, lt, sg) {
  const B = sg.B;
  g.fillStyle = '#EEF0F8'; g.fillRect(0, 0, W, H);
  // app header: level + hearts chip, like the real game screen
  g.fillStyle = '#111735'; g.font = '700 60px Fredoka'; g.textAlign = 'center'; g.fillText('Level 37', W / 2, 330);
  g.fillStyle = '#9AA3C2'; g.font = '500 36px Fredoka'; g.fillText('Free every arrow', W / 2, 390);
  // board card
  g.save(); g.shadowColor = 'rgba(17,23,53,.12)'; g.shadowBlur = 40; g.shadowOffsetY = 12;
  g.fillStyle = '#fff'; g.beginPath(); g.roundRect(60, 500, 960, 960, 48); g.fill(); g.restore();
  g.fillStyle = '#B9BEE0';
  for (let i = 0; i < B.N; i++) for (let j = 0; j < B.N; j++) { g.beginPath(); g.arc(B.ox + (i + .5) * B.c, B.oy + (j + .5) * B.c, 7, 0, TAU); g.fill(); }
  // bottom tool chips (undo · hint · restart)
  for (let i = 0; i < 3; i++) { const x = W / 2 + (i - 1) * 190; g.fillStyle = '#F1F2FA'; g.beginPath(); g.arc(x, 1600, 62, 0, TAU); g.fill(); }
  g.strokeStyle = '#111735'; g.lineWidth = 9; g.lineCap = 'round'; g.lineJoin = 'round';
  g.beginPath(); g.arc(W / 2 - 190, 1600, 24, Math.PI * .9, Math.PI * 2.3); g.stroke();                    // undo
  g.beginPath(); g.moveTo(W / 2, 1578); g.lineTo(W / 2, 1610); g.stroke(); g.beginPath(); g.arc(W / 2, 1628, 3, 0, TAU); g.stroke(); // hint (!)
  g.beginPath(); g.arc(W / 2 + 190, 1600, 24, -Math.PI * .3, Math.PI * 1.3); g.stroke();                   // restart
  const sw = 21, hl = 44, hw = 30;
  for (const { a, st } of arrowsAt(B, lt)) {
    let pts = body(B, a, st.s); if (pts.length < 2) continue;
    const red = st.flash > 0 && Math.floor(lt * 16) % 2 === 0;
    const col = red ? '#EF4444' : APPCOL[a.col];
    const shake = st.flash * 10 * Math.sin(lt * 90);
    pts = pts.map(p => [p[0] + shake, p[1]]);
    const hd = headPts(pts, hl, hw);
    g.strokeStyle = col; g.lineWidth = sw; g.lineCap = 'round'; g.lineJoin = 'round';
    pathOf(g, trimHead(pts, hl * .55)); g.stroke();
    g.fillStyle = col; g.beginPath(); g.moveTo(...hd.tri[0]); g.lineTo(...hd.tri[1]); g.lineTo(...hd.tri[2]); g.closePath(); g.fill();
    g.lineWidth = 6; g.strokeStyle = col; g.stroke();
  }
}

// ───────── 2. Wax crayon on paper ─────────
let tooth = null, crayLayer = null, paper = null;
function crayonAssets() {
  if (tooth) return;
  const r = mulberry(99);
  tooth = mk(540, 960); const tg = tooth.getContext('2d'), id = tg.createImageData(540, 960);
  for (let i = 0; i < 540 * 960; i++) { const v = r(); id.data[i * 4 + 3] = v > .62 ? Math.min(255, (v - .62) * 900) : 0; }
  tg.putImageData(id, 0, 0);
  crayLayer = mk();
  paper = mk(); const pg = paper.getContext('2d');
  pg.fillStyle = '#FFF4DC'; pg.fillRect(0, 0, W, H);
  for (let i = 0; i < 9000; i++) { pg.fillStyle = `rgba(150,110,60,${.03 + r() * .05})`; pg.fillRect(r() * W, r() * H, 2 + r() * 3, 1 + r() * 2); }
}
const CRAY = { blue: '#1f6fe0', red: '#e8342e', green: '#2fae3a', orange: '#ff8a1c', ink: '#2b2560' };
function crayStroke(g, pts, col, w, seed, passes = 3) {
  const r = mulberry(seed);
  for (let p = 0; p < passes; p++) {
    g.strokeStyle = col; g.globalAlpha = .55; g.lineWidth = w * (.75 + r() * .3); g.lineCap = 'round'; g.lineJoin = 'round';
    g.beginPath();
    pts.forEach((pt, i) => {
      const x = pt[0] + (r() - .5) * 9, y = pt[1] + (r() - .5) * 9;
      if (i === 0) g.moveTo(x, y); else {
        const a = pts[i - 1], mx = (a[0] + pt[0]) / 2 + (r() - .5) * 10, my = (a[1] + pt[1]) / 2 + (r() - .5) * 10;
        g.quadraticCurveTo(mx, my, x, y);
      }
    });
    g.stroke();
  }
  g.globalAlpha = 1;
}
function drawCrayon(g, lt, sg) {
  crayonAssets();
  const B = sg.B, lq = q(lt, 8), step = Math.floor(lq * 8);
  g.drawImage(paper, 0, 0);
  const L = crayLayer.getContext('2d'); L.clearRect(0, 0, W, H);
  // margin doodles: a sun and a few stars, so it reads as a kid's drawing at a glance
  crayStroke(L, Array.from({ length: 25 }, (_, i) => [900 + Math.cos(i / 24 * TAU) * 70, 300 + Math.sin(i / 24 * TAU) * 70]), '#ffc21a', 26, 5 + step % 2);
  for (let k = 0; k < 8; k++) { const a = k / 8 * TAU; crayStroke(L, [[900 + Math.cos(a) * 110, 300 + Math.sin(a) * 110], [900 + Math.cos(a) * 160, 300 + Math.sin(a) * 160]], '#ffc21a', 14, 40 + k + step % 2, 2); }
  // grid dots, little indigo scribbles
  for (let i = 0; i < B.N; i++) for (let j = 0; j < B.N; j++) { const x = B.ox + (i + .5) * B.c, y = B.oy + (j + .5) * B.c; crayStroke(L, [[x - 6, y], [x + 6, y + 2], [x, y - 5], [x - 2, y + 6]], CRAY.ink, 9, i * 7 + j + step % 2, 1); }
  const sw = 34, hl = 64, hw = 46;
  for (const { a, st } of arrowsAt(B, lq)) {
    const pts = body(B, a, st.s); if (pts.length < 2) continue;
    const seed = a.id.charCodeAt(0) * 13 + (step % 3);
    crayStroke(L, trimHead(pts, hl * .5), CRAY[a.col], sw, seed);
    const hd = headPts(pts, hl, hw), [T, b1, b2] = hd.tri;
    // head: zig-zag hatching that runs past its edges + a scribbled outline
    const r = mulberry(seed + 5); L.strokeStyle = CRAY[a.col]; L.lineWidth = 10; L.globalAlpha = .7; L.beginPath();
    for (let k = 0; k <= 8; k++) { const u = k / 8, p1 = [lerp(b1[0], T[0], u), lerp(b1[1], T[1], u)], p2 = [lerp(b2[0], T[0], u), lerp(b2[1], T[1], u)]; if (k % 2) { L.lineTo(p1[0] + (r() - .5) * 8, p1[1] + (r() - .5) * 8); L.lineTo(p2[0], p2[1]); } else { L.lineTo(p2[0] + (r() - .5) * 8, p2[1] + (r() - .5) * 8); L.lineTo(p1[0], p1[1]); } }
    L.stroke(); L.globalAlpha = 1;
    crayStroke(L, [T, b1, b2, T], CRAY[a.col], 12, seed + 9, 2);
  }
  // paper tooth eats the wax
  L.globalCompositeOperation = 'destination-out'; L.drawImage(tooth, (step % 2) * 3, 0, W, H); L.globalCompositeOperation = 'source-over';
  g.save(); g.globalCompositeOperation = 'multiply'; g.drawImage(crayLayer, 0, 0); g.restore();
  // a crayon-lettered hint in the medium's own hand
  g.save(); g.fillStyle = '#2b2560'; g.globalAlpha = .85; g.font = '64px Gochi'; g.textAlign = 'center'; g.fillText('tap the free one', W / 2, 1610); g.restore();
}

// ───────── 3. 8-bit pixel ─────────
const PW = 135, PH = 240;
let pix = null;
const PIXCOL = { bg: '#0d0b1e', grid: '#2b2d6e', blue: '#3fa9f5', red: '#ff4d4d', green: '#6ee04a', yellow: '#ffd23f', ol: '#000000', white: '#ffffff' };
function drawPixel(g, lt, sg) {
  if (!pix) pix = mk(PW, PH);
  const p = pix.getContext('2d'), B = sg.B, lq = q(lt, 12), f = Math.floor(lq * 12);
  p.imageSmoothingEnabled = false;
  p.fillStyle = PIXCOL.bg; p.fillRect(0, 0, PW, PH);
  const r = mulberry(3); for (let i = 0; i < 60; i++) { const x = r() * PW | 0, y = r() * PH | 0; p.fillStyle = (i + f) % 9 === 0 ? PIXCOL.white : '#3b3a6e'; p.fillRect(x, y, 1, 1); }
  // board frame
  p.fillStyle = '#1b1a3c'; p.fillRect(B.ox - 4, B.oy - 4, B.N * B.c + 8, B.N * B.c + 8);
  p.fillStyle = PIXCOL.grid; p.fillRect(B.ox - 4, B.oy - 4, B.N * B.c + 8, 1); p.fillRect(B.ox - 4, B.oy + B.N * B.c + 3, B.N * B.c + 8, 1);
  for (let i = 0; i < B.N; i++) for (let j = 0; j < B.N; j++) p.fillRect(Math.round(B.ox + (i + .5) * B.c) - 1, Math.round(B.oy + (j + .5) * B.c) - 1, 2, 2);
  const seg = (a, b, w, col) => { const x0 = Math.round(Math.min(a[0], b[0]) - w / 2), y0 = Math.round(Math.min(a[1], b[1]) - w / 2); p.fillStyle = col; p.fillRect(x0, y0, Math.round(Math.abs(b[0] - a[0])) + w, Math.round(Math.abs(b[1] - a[1])) + w); };
  let bonkAt = null;
  for (const pass of [0, 1]) for (const { a, st } of arrowsAt(B, lq)) {
    const pts = body(B, a, st.s).map(v => [Math.round(v[0]), Math.round(v[1])]); if (pts.length < 2) continue;
    const red = st.flash > 0 && f % 2 === 0, col = red ? PIXCOL.red : PIXCOL[a.col];
    const hd = headPts(pts, 7, 6), T = hd.tri[0], d = hd.d;
    const bodyPts = trimHead(pts, 5).map(v => [Math.round(v[0]), Math.round(v[1])]);
    for (let i = 1; i < bodyPts.length; i++) seg(bodyPts[i - 1], bodyPts[i], pass ? 4 : 6, pass ? col : PIXCOL.ol);
    // pixel arrowhead: rows of a triangle
    for (let k = 0; k < 7; k++) {
      const half = pass ? Math.round((7 - k) * .75) : Math.round((7 - k) * .75) + 1, cx = T[0] - d[0] * (7 - k), cy = T[1] - d[1] * (7 - k);
      p.fillStyle = pass ? col : PIXCOL.ol;
      if (d[0]) p.fillRect(Math.round(cx), Math.round(cy - half), 1, half * 2 + 1); else p.fillRect(Math.round(cx - half), Math.round(cy), half * 2 + 1, 1);
    }
    if (a.hero && st.flash > 0) bonkAt = [T[0] + d[0] * 3, T[1] + d[1] * 3, st.flash];
  }
  if (bonkAt) {     // bonk: four yellow pixel stars circling the head
    const [x, y, fl] = bonkAt;
    for (let k = 0; k < 4; k++) { const a = k / 4 * TAU + f * .6, sx = Math.round(x + Math.cos(a) * 9), sy = Math.round(y + Math.sin(a) * 6 - 6); p.fillStyle = PIXCOL.yellow; p.fillRect(sx - 1, sy, 3, 1); p.fillRect(sx, sy - 1, 1, 3); }
    if (fl > .3) { p.fillStyle = PIXCOL.white; p.fillRect(Math.round(x) - 1, Math.round(y) - 1, 3, 3); }
  }
  if (sg.bonkT != null && lq >= sg.bonkT) {
    p.font = '8px Press'; p.textAlign = 'center'; p.textBaseline = 'top';
    p.fillStyle = PIXCOL.ol; p.fillText('BLOCKED!', PW / 2 + 1, 197); p.fillStyle = f % 4 < 2 ? PIXCOL.red : PIXCOL.white; p.fillText('BLOCKED!', PW / 2, 196);
  }
  const shake = sg.bonkT != null && lq >= sg.bonkT && lq < sg.bonkT + .25 ? (f % 2 ? 8 : -8) : 0;
  g.imageSmoothingEnabled = false; g.fillStyle = PIXCOL.bg; g.fillRect(0, 0, W, H);
  g.drawImage(pix, shake, 0, W, H); g.imageSmoothingEnabled = true;
}

// ───────── 4. Risograph (blue, pink, yellow plates) ─────────
let plates = null, dots = null, grain = null;
const RISO_INK = { blue: '#0078BF', pink: '#FF48B0', yellow: '#FFE800' };
const PLATE_OF = { blue: ['blue'], pink: ['pink'], yellow: ['yellow'], orange: ['pink', 'yellow'] };
function rasterAssets() {
  if (plates) return;
  plates = { blue: mk(), pink: mk(), yellow: mk() };
  dots = mk(16, 16); const d = dots.getContext('2d'); d.fillStyle = '#000'; d.beginPath(); d.arc(8, 8, 4.6, 0, TAU); d.fill();
  grain = mk(540, 960); const gg = grain.getContext('2d'), r = mulberry(17);
  for (let i = 0; i < 16000; i++) { gg.fillStyle = `rgba(60,40,30,${.05 + r() * .12})`; gg.fillRect(r() * 540, r() * 960, 1, 1); }
}
function drawRiso(g, lt, sg) {
  rasterAssets();
  const B = sg.B, lq = q(lt, 12), f = Math.floor(lq * 12);
  const ctx = {}; for (const k in plates) { const c = plates[k].getContext('2d'); c.globalCompositeOperation = 'source-over'; c.clearRect(0, 0, W, H); ctx[k] = c; }
  // halftone decor: a yellow sun, a pink band, blue tint under the board
  const pat = c => { const pt = c.createPattern(dots, 'repeat'); pt.setTransform(new DOMMatrix().rotate(c === ctx.yellow ? 0 : c === ctx.pink ? 15 : 45)); return pt; };
  ctx.yellow.fillStyle = pat(ctx.yellow); ctx.yellow.beginPath(); ctx.yellow.arc(820, 330, 210, 0, TAU); ctx.yellow.fill();
  ctx.pink.fillStyle = pat(ctx.pink); ctx.pink.fillRect(0, 1500, W, 260);
  ctx.blue.fillStyle = pat(ctx.blue); ctx.blue.globalAlpha = .55; ctx.blue.fillRect(B.ox - 30, B.oy - 30, B.N * B.c + 60, B.N * B.c + 60); ctx.blue.globalAlpha = 1;
  // knock the board area out of the pink and yellow plates (paper-white halo)
  for (const k of ['pink', 'yellow']) { ctx[k].globalCompositeOperation = 'destination-out'; ctx[k].fillRect(B.ox - 30, B.oy - 30, B.N * B.c + 60, B.N * B.c + 60); ctx[k].globalCompositeOperation = 'source-over'; }
  ctx.blue.fillStyle = '#000';
  for (let i = 0; i < B.N; i++) for (let j = 0; j < B.N; j++) { ctx.blue.beginPath(); ctx.blue.arc(B.ox + (i + .5) * B.c, B.oy + (j + .5) * B.c, 9, 0, TAU); ctx.blue.fill(); }
  const sw = 40, hl = 70, hw = 52;
  for (const { a, st } of arrowsAt(B, lq)) {
    const pts = body(B, a, st.s); if (pts.length < 2) continue;
    const hd = headPts(pts, hl, hw);
    for (const pl of PLATE_OF[a.col]) {
      const c = ctx[pl];
      // white halo: knock out other plates around the hero
      c.strokeStyle = '#000'; c.fillStyle = '#000'; c.lineWidth = sw; c.lineCap = 'butt'; c.lineJoin = 'miter';
      pathOf(c, trimHead(pts, hl * .6)); c.stroke();
      c.beginPath(); c.moveTo(...hd.tri[0]); c.lineTo(...hd.tri[1]); c.lineTo(...hd.tri[2]); c.closePath(); c.fill();
    }
  }
  // composite: tint each plate, multiply onto paper, misregistered; a plate kick on every tap
  g.fillStyle = '#F4EEE1'; g.fillRect(0, 0, W, H);
  const kick = (sg.taps || []).some(tk => lq >= tk && lq < tk + 2 / 12) ? 1 : 0;
  const off = { blue: [-3 - kick * 9, 2], pink: [4 + kick * 7, -3], yellow: [1, 4 + kick * 6] };
  for (const k of ['yellow', 'pink', 'blue']) {
    const c = ctx[k]; c.globalCompositeOperation = 'source-in'; c.fillStyle = RISO_INK[k]; c.fillRect(0, 0, W, H); c.globalCompositeOperation = 'source-over';
    g.save(); g.globalCompositeOperation = 'multiply'; g.globalAlpha = .92; g.drawImage(plates[k], off[k][0], off[k][1]); g.restore();
  }
  g.save(); g.globalCompositeOperation = 'multiply'; g.drawImage(grain, 0, 0, W, H); g.restore();
  // printed caption in the medium's own type
  g.save(); g.globalCompositeOperation = 'multiply'; g.fillStyle = RISO_INK.blue; g.font = '700 64px Fredoka'; g.textAlign = 'left'; g.fillText('Nº 4', 90, 1660); g.restore();
}

// ───────── 5. Neon tubes (the opening board again) ─────────
const NEON = { blue: '#2E8BFF', red: '#FF2E4D', green: '#39FF6A', navy: '#2EE6FF', yellow: '#FFD21F', purple: '#B04DFF', orange: '#FF7A1A' };
let wall = null;
function neonAssets() {
  if (wall) return;
  wall = mk(); const w = wall.getContext('2d'); w.fillStyle = '#09070f'; w.fillRect(0, 0, W, H);
  w.strokeStyle = '#15111f'; w.lineWidth = 4;
  for (let y = 0; y < H; y += 60) { w.beginPath(); w.moveTo(0, y); w.lineTo(W, y); w.stroke(); for (let x = (y / 60 % 2) * 70; x < W; x += 140) { w.beginPath(); w.moveTo(x, y); w.lineTo(x, y + 60); w.stroke(); } }
  const gr = w.createRadialGradient(W / 2, 1000, 100, W / 2, 1000, 1100); gr.addColorStop(0, 'rgba(0,0,0,0)'); gr.addColorStop(1, 'rgba(0,0,0,.75)'); w.fillStyle = gr; w.fillRect(0, 0, W, H);
}
function tube(g, draw, col, on = 1) {
  g.save(); g.globalCompositeOperation = 'lighter'; g.lineCap = 'round'; g.lineJoin = 'round';
  for (const [w, a] of [[54, .07], [34, .14], [20, .35], [11, .8]]) { g.strokeStyle = col; g.globalAlpha = a * on; g.lineWidth = w; draw(); g.stroke(); }
  g.strokeStyle = '#ffffff'; g.globalAlpha = .75 * on; g.lineWidth = 4; draw(); g.stroke();
  g.restore();
}
function drawNeon(g, lt, sg) {
  neonAssets();
  const B = sg.B;
  g.drawImage(wall, 0, 0);
  g.save(); g.globalCompositeOperation = 'lighter'; g.fillStyle = 'rgba(120,110,200,.35)';
  for (let i = 0; i < B.N; i++) for (let j = 0; j < B.N; j++) { g.beginPath(); g.arc(B.ox + (i + .5) * B.c, B.oy + (j + .5) * B.c, 5, 0, TAU); g.fill(); }
  g.restore();
  const hl = 42, hw = 34;
  for (const { a, st } of arrowsAt(B, lt)) {
    const pts = body(B, a, st.s); if (pts.length < 2) continue;
    const ign = clamp(lt / .25), flick = lt < .25 ? (Math.floor(lt * 40 + a.id.charCodeAt(0)) % 3 ? 1 : .25) : 1;
    const hd = headPts(pts, hl, hw);
    tube(g, () => pathOf(g, trimHead(pts, 4)), NEON[a.col], ign * flick);
    tube(g, () => { g.beginPath(); g.moveTo(...hd.tri[1]); g.lineTo(...hd.tri[0]); g.lineTo(...hd.tri[2]); }, NEON[a.col], ign * flick);
  }
  // CLEARED! sign
  if (sg.clearT != null && lt >= sg.clearT) {
    const u = lt - sg.clearT, on = u < .2 ? (Math.floor(u * 30) % 2 ? 1 : .3) : 1;
    g.save(); g.font = '150px Monoton'; g.textAlign = 'center'; g.globalCompositeOperation = 'lighter';
    for (const [w, a] of [[30, .1], [16, .25], [7, .7]]) { g.strokeStyle = '#ff3fb4'; g.globalAlpha = a * on; g.lineWidth = w; g.strokeText('CLEARED', W / 2, 1040); }
    g.globalAlpha = on; g.fillStyle = '#ffd6f0'; g.fillText('CLEARED', W / 2, 1040); g.restore();
  }
  if (sg.flashT != null) { const u = (lt - sg.flashT) / .18; if (u >= 0 && u < 1) { g.fillStyle = `rgba(200,225,255,${.55 * (1 - u)})`; g.fillRect(0, 0, W, H); } }
}

// ───────── Game table: board + events in beats ─────────
export function makeGames(S) {
  const G = {};
  const ev = (B, id, kind, t, dur) => B.byId[id].ev.push({ t, kind, dur });
  { const s = S.HOOK, b = s.beat, B = board(6, 90, 530, 150, KNOT); ev(B, 'A', 'bump', 3 * b, .35);
    G.HOOK = { B, draw: drawApp, taps: [{ k: 3, id: 'A' }], fps: 0 }; }
  { const s = S.G1, b = s.beat, B = board(4, 120, 560, 210, CRAYON); ev(B, 'H', 'escape', 2 * b, .75);
    G.G1 = { B, draw: drawCrayon, taps: [{ k: 2, id: 'H' }], fps: 8 }; }
  { const s = S.G2, b = s.beat, B = board(5, 12, 70, 22, PIXEL); ev(B, 'H', 'bump', 2 * b, .45);
    G.G2 = { B, draw: drawPixel, taps: [{ k: 2, id: 'H' }], fps: 12, pixel: 8, bonkT: 2 * b + .05 }; }
  { const s = S.G3, b = s.beat, B = board(4, 140, 600, 200, RISO);
    const order = [['a', 2], ['H', 2.5], ['c', 3], ['d', 3.5]]; for (const [id, k] of order) ev(B, id, 'escape', k * b, .4);
    G.G3 = { B, draw: drawRiso, taps: order.map(([id, k]) => ({ k, id })), fps: 12 }; G.G3.tapsT = order.map(([, k]) => k * b); }
  { const s = S.G4, b = s.beat, B = board(6, 90, 530, 150, KNOT);
    const order = [['B', 2], ['A', 4], ['C', 4.5], ['G', 4.75], ['D', 5], ['E', 5.25]]; for (const [id, k] of order) ev(B, id, 'escape', k * b, .36);
    G.G4 = { B, draw: drawNeon, taps: order.map(([id, k]) => ({ k, id })), fps: 0, clearT: 6 * b, flashT: 4 * b }; }
  return G;
}
// Draw one game frame, glove included (the host's hand reaching into the screen)
export function drawGame(g, id, G, S, lt) {
  const sg = G[id], s = S[id];
  sg.draw(g, lt, { B: sg.B, bonkT: sg.bonkT, taps: sg.tapsT, clearT: sg.clearT, flashT: sg.flashT });
  const sc = sg.pixel || 1;
  const taps = sg.taps.map(tp => { let [x, y] = tapPoint(sg.B, sg.B.byId[tp.id]); return { tk: tp.k * s.beat, x: x * sc, y: y * sc, hover: id === 'G4' && tp.id === 'A' ? 1.1 : 0 }; });
  const ring = id === 'G1' ? '#2b2560' : id === 'G3' ? '#0078BF' : '#ffffff';
  for (const tp of taps) tapRing(g, lt, tp.tk, tp.x, tp.y, ring);
  // one glove per game: quick taps (< 0.6 s apart) chain from target to target
  const groups = []; for (const tp of taps) { const last = groups[groups.length - 1]; if (last && (tp.tk - last[last.length - 1].tk < .6 || tp.hover)) last.push(tp); else groups.push([tp]); }
  for (const gr of groups) {
    const f = gr[0], l = gr[gr.length - 1]; let gp = null;
    if (lt < f.tk) gp = gloveAt(lt, f.tk, f.x, f.y, { hover: f.hover });
    else if (lt >= l.tk) gp = gloveAt(lt, l.tk, l.x, l.y);
    else {
      let i = 0; while (i + 1 < gr.length && gr[i + 1].tk <= lt) i++;
      const A = gr[i], B = gr[i + 1], a = lt - A.tk, span = B.tk - A.tk;
      if (B.hover) {   // glide over the next target, hover and hesitate, then press
        const hx = B.x + 70, hy = B.y + 95, b = lt - B.tk;
        if (b < -.14) { const u = eio(clamp((a - .08) / .3)), w = u >= 1 ? Math.sin(b * 7) * 6 : 0; gp = { x: lerp(A.x, hx, u) + w, y: lerp(A.y, hy, u) + w, press: a < .08 ? 1 : 0 }; }
        else { const u = eio(clamp((b + .14) / .12)), w = Math.sin(-.14 * 7) * 6; gp = { x: lerp(hx + w, B.x, u), y: lerp(hy + w, B.y, u), press: b > -.03 ? 1 : 0 }; }
      } else {
        const u = eio(clamp((a - .06) / (span - .1))), lift = Math.sin(Math.PI * u) * 60;
        gp = { x: lerp(A.x, B.x, u) + lift, y: lerp(A.y, B.y, u) + lift, press: a < .08 || lt > B.tk - .04 ? 1 : 0 };
      }
    }
    if (gp) glove(g, gp.x, gp.y, .95, { press: gp.press });
  }
}
