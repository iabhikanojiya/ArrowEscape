// Arrow Escape puzzle geometry, shared by every medium.
// An arrow is a grid polyline; its head is the last point; it escapes along its own track, bends and all,
// then out along the arrowhead direction (the game's "slithering window").
import { clamp } from '/core/lib.js';

export function dirOf(pts) {
  const a = pts[pts.length - 2], b = pts[pts.length - 1];
  return [Math.sign(b[0] - a[0]), Math.sign(b[1] - a[1])];
}
const plen = pts => { let L = 0; for (let i = 1; i < pts.length; i++) L += Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1]); return L; };

// Sub-polyline of `pts` between arc lengths s0 and s1
function window(pts, s0, s1) {
  const out = []; let acc = 0;
  for (let i = 1; i < pts.length; i++) {
    const a = pts[i - 1], b = pts[i], L = Math.hypot(b[0] - a[0], b[1] - a[1]);
    const lo = acc, hi = acc + L;
    if (hi >= s0 && lo <= s1 && L > 0) {
      const u0 = clamp((s0 - lo) / L), u1 = clamp((s1 - lo) / L);
      const p0 = [a[0] + (b[0] - a[0]) * u0, a[1] + (b[1] - a[1]) * u0], p1 = [a[0] + (b[0] - a[0]) * u1, a[1] + (b[1] - a[1]) * u1];
      if (!out.length) out.push(p0); else { const l = out[out.length - 1]; if (Math.hypot(l[0] - p0[0], l[1] - p0[1]) > 1e-6) out.push(p0); }
      out.push(p1);
    }
    acc = hi;
  }
  return out;
}

// Board: N×N cells, origin (ox, oy) in px, cell size c.
export function board(N, ox, oy, c, arrows) {
  const B = { N, ox, oy, c, arrows: arrows.map(a => ({ ...a })) };
  for (const a of B.arrows) {
    a.dir = dirOf(a.pts); a.len = plen(a.pts);
    const h = a.pts[a.pts.length - 1], far = N + a.len + 10;
    a.track = [...a.pts, [h[0] + a.dir[0] * far, h[1] + a.dir[1] * far]];
    a.ev = a.ev || [];
  }
  B.byId = Object.fromEntries(B.arrows.map(a => [a.id, a]));
  return B;
}
export const px = (B, p) => [B.ox + (p[0] + .5) * B.c, B.oy + (p[1] + .5) * B.c];

// Offset s (in cells along the track) and flash for arrow a at local time lt.
// ev: {t, kind: 'escape'|'bump', dur}
export function stateAt(a, lt) {
  let s = 0, flash = 0, gone = false, moving = false;
  for (const e of a.ev) {
    if (lt < e.t) continue;
    const u = (lt - e.t) / e.dur;
    if (e.kind === 'escape') {
      if (u >= 1) { gone = true; s = 99; }
      else { s = u * (a.len + 9); moving = true; }   // linear: constant speed through the corners
    } else if (e.kind === 'bump') {
      if (u < 1) { s = .34 * (u < .3 ? Math.sin(u / .3 * Math.PI / 2) : Math.cos((u - .3) / .7 * Math.PI / 2) ** 2); }
      const fu = (lt - e.t) / .5; if (fu < 1) flash = 1 - fu;
    }
  }
  return { s, flash, gone, moving };
}
// The visible body, in px, for offset s
export function body(B, a, s) {
  const w = window(a.track, s, s + a.len);
  return w.map(p => px(B, p));
}
// A point to tap: middle of the body at rest
export function tapPoint(B, a) {
  const w = window(a.pts, a.len * .5, a.len * .5 + .001);
  return px(B, w[0]);
}

// ── Puzzles ──
// The opening board (hook, in the app's own look) and the finale (neon) are the SAME board.
export const KNOT = [
  { id: 'A', pts: [[1, 4], [1, 2], [4, 2]], col: 'blue', hero: true },   // blocked by B
  { id: 'B', pts: [[5, 1], [5, 4]], col: 'yellow' },                         // free (down)
  { id: 'C', pts: [[0, 5], [3, 5]], col: 'green' },                       // free (right)
  { id: 'D', pts: [[2, 0], [0, 0], [0, 3]], col: 'navy' },                // after C
  { id: 'E', pts: [[4, 4], [4, 3], [2, 3]], col: 'orange' },              // after A and D
  { id: 'G', pts: [[3, 1], [4, 1]], col: 'purple' },                      // after B
];
export const CRAYON = [
  { id: 'H', pts: [[0, 3], [0, 1], [2, 1]], col: 'blue', hero: true },    // free (right)
  { id: 'R', pts: [[3, 3], [3, 2], [1, 2]], col: 'red' },
  { id: 'Gr', pts: [[1, 0], [3, 0]], col: 'green' },
  { id: 'O', pts: [[1, 3], [2, 3]], col: 'orange' },
];
export const PIXEL = [
  { id: 'H', pts: [[0, 4], [0, 2], [2, 2], [2, 1], [3, 1]], col: 'blue', hero: true }, // blocked by R
  { id: 'R', pts: [[4, 1], [4, 3]], col: 'red' },
  { id: 'Gr', pts: [[1, 4], [4, 4]], col: 'green' },
  { id: 'Y', pts: [[1, 0], [3, 0]], col: 'yellow' },
];
export const RISO = [
  { id: 'a', pts: [[3, 0], [3, 1]], col: 'pink' },                       // free (down)
  { id: 'H', pts: [[0, 3], [0, 1], [2, 1]], col: 'blue', hero: true },    // after a
  { id: 'c', pts: [[2, 3], [2, 2], [1, 2]], col: 'yellow' },              // after H
  { id: 'd', pts: [[3, 3], [3, 2]], col: 'orange' },                      // after a
];
