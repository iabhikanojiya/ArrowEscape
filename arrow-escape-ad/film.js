// Assembly: home stage, phone push-in/return, command words, stamps, lives, end card, events, subtitles, texts.
import { clamp, lerp, eo, ei, eio, back, mulberry } from '/core/lib.js';
import { SEGS, S, DUR, find, bt, at, HIT } from './timeline.js';
import { P, K, setCtx, part, rrect, circ, poly, line, outlined, heart } from './toon.js';
import { makeGames, drawGame, glove, gloveAt, fuse } from './media.js';
export { DUR };
const W = 1080, H = 1920, TAU = Math.PI * 2;
const G = makeGames(S);
const mk = () => { const c = document.createElement('canvas'); c.width = W; c.height = H; return c; };
const GC = mk(), gc = GC.getContext('2d');
let icon = null, badge = null;
export async function loadImages() {
  const ld = src => new Promise((res, rej) => { const i = new Image(); i.onload = () => res(i); i.onerror = rej; i.src = src; });
  icon = await ld('assets/icon.png'); badge = await ld('assets/gplay_badge.png');
}

// ── phone geometry and camera ──
const SR = { x: 207, y: 372, w: 666, h: 1196, cy: 970 };
const KS = SR.h / H;                 // game frame → phone screen scale
const ZIN = 1 / KS;
const PUSH = .25, RET = .33;
function camera(g, e) {              // e = 0 (wide stage) → 1 (screen fills the frame)
  const z = Math.exp(lerp(0, Math.log(ZIN), e));
  g.translate(W / 2, 960 + (SR.cy - 960) * (1 - e)); g.scale(z, z); g.translate(-W / 2, -SR.cy);
}
// a game-frame point to the frame, for camera e
const g2f = (x, y, e) => { const z = Math.exp(lerp(0, Math.log(ZIN), e)); const sx = W / 2 + (x - W / 2) * KS, sy = SR.cy + (y - 960) * KS; return [W / 2 + (sx - W / 2) * z, 960 + (SR.cy - 960) * (1 - e) + (sy - SR.cy) * z]; };

// ── command word: slams in, holds, shrinks into a corner tag (or flies out) ──
const cmdSize = txt => Math.min(250, 880 / (txt.length * .66));
function cmdPose(txt, lt, hold, o = {}) {
  const inT = .12, shrink = .2, big = o.size || cmdSize(txt), cx = o.x ?? 540, cy = o.y ?? 860;
  const tagS = .36, tagX = 40 + big * txt.length * .66 * tagS / 2, tagY = 190;
  if (lt < inT) return { s: lerp(1.9, .92, eo(lt / inT)), x: cx, y: cy, big };
  if (lt < inT + .08) return { s: lerp(.92, 1, (lt - inT) / .08), x: cx, y: cy, big };
  if (lt < hold) return { s: 1 + (lt - inT) * .03, x: cx, y: cy, big };
  if (o.noTag) { const u = (lt - hold) / .15; return u >= 1 ? null : { s: lerp(1.02, 1.6, u), x: cx, y: cy, big, a: 1 - u }; }
  if (lt < hold + shrink) { const u = eo((lt - hold) / shrink); return { s: lerp(1.02, tagS, u), x: lerp(cx, tagX, u), y: lerp(cy, tagY, u), big, burst: 1 - u }; }
  return { s: tagS, x: tagX, y: tagY, big, tag: true };
}
function command(g, txt, lt, hold, o = {}) {
  if (lt < 0) return;
  const p = cmdPose(txt, lt, hold, o); if (!p) return;
  g.save(); if (p.a != null) g.globalAlpha = p.a;
  g.translate(p.x, p.y); g.rotate(-.06); g.transform(1, 0, -.12, 1, 0, 0); g.scale(p.s, p.s);
  const big = p.big;
  if (!p.tag) {
    g.save(); g.globalAlpha *= p.burst ?? 1; g.fillStyle = o.burst || P.yellow; g.strokeStyle = P.ink; g.lineWidth = 10; g.beginPath();
    const w = big * txt.length * .66 + 140, h = big * 1.05;
    for (let i = 0; i <= 28; i++) { const aa = i / 28 * TAU, rr = i % 2 ? .8 : 1.05; g.lineTo(Math.cos(aa) * w * .5 * rr, Math.sin(aa) * h * .5 * rr - big * .35); }
    g.closePath(); g.fill(); g.stroke(); g.restore();
  }
  outlined(g, txt, 0, 0, { font: `${big}px Titan`, lw: 22, stroke: P.ink, fill: P.white, shadow: p.tag ? P.ink : (o.drop || P.red), sd: [8, 14] });
  g.restore();
}
function stamp(g, ok, x, y, lt, s = 1) {
  if (lt < 0) return;
  const k = lt < .1 ? lerp(2.2, .95, eo(lt / .1)) : lt < .18 ? lerp(.95, 1, (lt - .1) / .08) : 1;
  g.save(); setCtx(g); g.translate(x, y); g.scale(s * k, s * k); g.rotate(ok ? -.12 : .1); K.s = s * k;
  if (ok) { part(circ(0, 0, 120), P.green, P.greenD, { sh: 12, lw: 12 }); outlined(g, 'OK!', 0, 34, { font: '100px Titan', lw: 16, fill: P.white }); }
  else { part(circ(0, 0, 120), P.red, P.redD, { sh: 12, lw: 12 }); line([[-54, -54], [54, 54]], 36, P.ink); line([[54, -54], [-54, 54]], 36, P.ink); line([[-54, -54], [54, 54]], 22, P.white); line([[54, -54], [-54, 54]], 22, P.white); }
  g.restore(); K.s = 1;
}
function caption(g, text, lt, dur, y = 1735) {
  if (lt < 0 || lt > dur) return;
  const k = lt < 1 / 12 ? .82 : lt < 2 / 12 ? .95 : 1, out = lt > dur - 1 / 12 ? .9 : 1;
  g.save(); setCtx(g); g.font = '64px Lilita'; const w = g.measureText(text).width + 170, h = 112;
  g.translate(W / 2, y); g.scale(k * out, k * out); K.s = 1;
  part(rrect(-w / 2, -h / 2, w, h, 32), P.yellow, P.yellowD, { sh: 7, lw: 7 });
  g.fillStyle = P.ink; g.textAlign = 'left'; g.textBaseline = 'middle'; g.fillText(text, -w / 2 + 120, 4);
  // small speaker icon
  g.save(); g.translate(-w / 2 + 64, 0); g.fillStyle = P.ink; g.beginPath(); g.moveTo(-18, -10); g.lineTo(-6, -10); g.lineTo(8, -22); g.lineTo(8, 22); g.lineTo(-6, 10); g.lineTo(-18, 10); g.closePath(); g.fill();
  g.strokeStyle = P.ink; g.lineWidth = 5; g.lineCap = 'round'; g.beginPath(); g.arc(10, 0, 16, -.8, .8); g.stroke(); g.beginPath(); g.arc(10, 0, 28, -.8, .8); g.stroke(); g.restore();
  g.restore();
}

// ── lives / level ──
const CR1 = at('hookCrack'), CR2 = at('g2Crack');
function livesAt(t) { return 3 - (t >= CR1) - (t >= CR2); }
function livesBoard(g, t, x, y) {
  setCtx(g); K.s = 1;
  part(rrect(x, y, 400, 150, 34), P.navyL, P.navy, { sh: 8, lw: 7 });
  const n = livesAt(t);
  for (let i = 0; i < 3; i++) {
    const cx = x + 75 + i * 125, cy = y + 78;
    const crT = i === 2 ? CR1 : i === 1 ? CR2 : null, cu = crT != null ? (t - crT) / .7 : -1;
    if (i < n) {
      const blink = n === 1 ? (Math.floor(t * 6) % 2 ? 1 : .45) : 1;
      g.save(); g.translate(cx, cy); g.globalAlpha = blink; const pulse = n === 1 ? 1 + .08 * Math.sin(t * 14) : 1; g.scale(pulse, pulse);
      part(heart(46), P.red, P.redD, { sh: 7, lw: 7 }); g.restore();
    } else if (cu >= 0 && cu < 1) {     // the heart cracks in two and falls
      for (const sgn of [-1, 1]) {
        g.save(); g.translate(cx + sgn * cu * 60, cy + (cu < .2 ? -20 * Math.sin(cu / .2 * Math.PI) : Math.pow((cu - .2) / .8, 2) * 500)); g.rotate(sgn * cu * 1.5); g.globalAlpha = 1 - clamp((cu - .7) / .3);
        g.beginPath(); g.rect(sgn < 0 ? -80 : 0, -80, 80, 160); g.clip(); part(heart(46), P.red, P.redD, { sh: 7, lw: 7 }); line([[0, -40], [-10, -10], [8, 10], [0, 46]], 7, P.ink); g.restore();
      }
    } else { g.save(); g.globalAlpha = .4; g.strokeStyle = P.gray; g.lineWidth = 5; g.setLineDash([10, 8]); g.translate(cx, cy); g.beginPath(); heart(42)(g); g.stroke(); g.restore(); }
  }
}
function levelBadge(g, n, x, y) {
  setCtx(g); K.s = 1;
  part(rrect(x, y, 280, 150, 30), P.yellow, P.yellowD, { sh: 8, lw: 7 });
  outlined(g, 'LEVEL', x + 140, y + 56, { font: '44px Lilita', lw: 0, fill: P.ink });
  outlined(g, String(n).padStart(2, '0'), x + 140, y + 128, { font: '70px Titan', lw: 10, fill: P.white });
}

// ── stage ──
function sunburst(g, t, speed, dark) {
  g.fillStyle = P.navy; g.fillRect(-W, -H, 3 * W, 3 * H);
  g.save(); g.translate(W / 2, 960); g.rotate(t * speed); g.fillStyle = P.navy2;
  for (let i = 0; i < 16; i++) { g.beginPath(); g.moveTo(0, 0); g.arc(0, 0, 2600, i / 16 * TAU, (i + .5) / 16 * TAU); g.closePath(); g.fill(); }
  g.restore();
}
function phone(g, screenDraw, o = {}) {
  setCtx(g); K.s = 1;
  part(rrect(175, 300, 730, 1340, 96), P.yellow, P.yellowD, { sh: 12, lw: 8 });
  part(rrect(195, 340, 690, 1268, 70), '#111735', null, { lw: 6 });
  g.save(); g.beginPath(); g.roundRect(SR.x, SR.y, SR.w, SR.h, 44); g.clip();
  g.fillStyle = '#000'; g.fillRect(SR.x, SR.y, SR.w, SR.h);
  screenDraw && screenDraw(g);
  g.restore();
  g.fillStyle = '#111735'; g.beginPath(); g.roundRect(470, 350, 140, 18, 9); g.fill();   // speaker slit
}
function drawScreenImage(g) { const w = W * KS, h = H * KS; g.drawImage(GC, W / 2 - w / 2, SR.cy - h / 2, w, h); }
function renderGameTo(id, lt) {
  const s = S[id], sg = G[id];
  gc.setTransform(1, 0, 0, 1, 0, 0); gc.globalAlpha = 1; gc.globalCompositeOperation = 'source-over';
  drawGame(gc, id, G, S, lt);
  // command word and fuse live in the game frame
  const hold = { HOOK: .6, G1: .62, G2: .55, G3: .45, G4: .5 }[id];
  command(gc, s.cmd, lt, hold);
  const p = clamp(lt / (s.beat * (id === 'G4' ? 7 : 4))), beats = id === 'G4' ? 7 : 4;
  fuse(gc, p, beats, lt);
}
// which game sits in the phone during a stage segment, and its local time
const PREV = { S1: 'HOOK', S2: 'G1', SPEED: 'G2', DARK: 'G3', END: 'G4' };
const NEXT = { S1: 'G1', S2: 'G2', SPEED: 'G3', DARK: 'G4' };
const switchT = id => id === 'DARK' ? S.DARK.t1 - PUSH : (S[id].t0 + S[id].t1) / 2;
const retStart = id => id === 'G4' ? S.G4.t1 + 1 : S[id].t0 + 4 * S[id].beat;   // the finale snaps straight to the end card
const lvlAt = t => { for (const id of ['G4', 'G3', 'G2', 'G1']) { const sw = id === 'G1' ? switchT('S1') : id === 'G2' ? switchT('S2') : id === 'G3' ? switchT('SPEED') : switchT('DARK'); if (t >= sw) return S[id].lvl; } return 1; };

function stageFrame(g, t, e, screen, o = {}) {
  g.save(); camera(g, e);
  const spd = t < S.S2.t0 ? .12 : t < S.SPEED.t0 ? .2 : t < S.END.t0 ? .32 : .5;
  sunburst(g, t, o.speedUp ? 1.4 : spd);
  // stage props slide away on the end card
  const endU = t >= S.END.t0 ? eo(clamp((t - S.END.t0) / .3)) : 0;
  g.save(); g.translate(0, -320 * endU);
  livesBoard(g, t, 40, 60); levelBadge(g, lvlAt(t), 760, 60);
  g.restore();
  // host's idle glove: bobs on every beat; frozen in the dark
  const sg = find(t), bph = sg.beat ? ((t - sg.t0) / sg.beat) % 1 : 0;
  const bob = o.dark ? 0 : -Math.abs(Math.sin(bph * Math.PI)) * 22;
  const drop = o.phoneDrop || 0;
  if (!o.noPhone) { g.save(); g.translate(0, drop); phone(g, screen); g.restore(); }
  if (o.stamp) stamp(g, o.stamp.ok, 540, 1080 + drop, o.stamp.lt, 1.3);
  if (o.glove) glove(g, o.glove.x, o.glove.y, 1.1, { press: o.glove.press });
  else if (!o.noIdleGlove) glove(g, 985, 1500 + bob, 1.0);
  g.restore();
}

// ── end card ──
const confetti = (() => { const r = mulberry(21), cols = [P.blue, P.red, P.green, P.yellow, '#ffffff']; return Array.from({ length: 26 }, () => ({ a: -Math.PI / 2 + (r() - .5) * 2.4, v: 900 + r() * 900, rot: r() * TAU, vr: (r() - .5) * 12, col: cols[(r() * 5) | 0], s: .7 + r() * .6 })); })();
function arrowGlyph(g, s, col) { g.save(); g.scale(s, s); g.fillStyle = col; g.strokeStyle = P.ink; g.lineWidth = 5; g.beginPath(); g.moveTo(-30, -9); g.lineTo(8, -9); g.lineTo(8, -22); g.lineTo(32, 0); g.lineTo(8, 22); g.lineTo(8, 9); g.lineTo(-30, 9); g.closePath(); g.fill(); g.stroke(); g.restore(); }
function endCard(g, t) {
  const s = S.END, e = t - s.t0, b = s.beat;
  const drop = e < b ? 0 : 1700 * ei(clamp((e - b) / (b * 1.2)));
  stageFrame(g, t, 0, gg => { renderGameTo('G4', t - S.G4.t0); drawScreenImage(gg); }, { phoneDrop: drop, noIdleGlove: true, noPhone: drop >= 1700 });
  // confetti arrows burst out of the phone
  for (const c of confetti) {
    const u = e; if (u > 2.2) continue;
    const x = 540 + Math.cos(c.a) * c.v * u, y = 900 + Math.sin(c.a) * c.v * u + 1400 * u * u;
    g.save(); g.translate(x, y); g.rotate(Math.atan2(Math.sin(c.a) * c.v + 2800 * u, Math.cos(c.a) * c.v)); arrowGlyph(g, c.s * 1.3, c.col); g.restore();
  }
  // the app icon springs out of the phone
  if (e >= b) {
    const u = clamp((e - b) / (b * 1.6)), k = back(u, 2.2);
    const size = lerp(240, 600, k), x = 540, y = lerp(980, 700, eo(u)), rot = Math.sin(e * 9) * .06 * (1 - u) + (1 - eo(u)) * -.3;
    g.save(); g.translate(x, y); g.rotate(rot); setCtx(g); K.s = 1;
    part(rrect(-size / 2 - 14, -size / 2 - 14, size + 28, size + 28, size * .24), P.white, '#cfd6ee', { sh: 14, lw: 9 });
    g.save(); g.beginPath(); g.roundRect(-size / 2, -size / 2, size, size, size * .2); g.clip(); g.drawImage(icon, -size / 2, -size / 2, size, size); g.restore();
    g.restore();
  }
  // DOWNLOAD NOW! (stays)
  command(g, 'DOWNLOAD NOW!', e - 3 * b, 99, { y: 1290, size: 100, drop: P.blue });
  // the official badge pops, the glove taps it
  if (e >= 4 * b) {
    const u = clamp((e - 4 * b) / .25), tk = 6 * b, squash = e >= tk && e < tk + .12 ? .93 : 1;
    const bw = 660 * back(u, 1.8) * squash, bh = bw * badge.height / badge.width;
    g.drawImage(badge, 540 - bw / 2, 1560 - bh / 2, bw, bh);
    const gp = gloveAt(e, tk, 600, 1570, { from: .9 });
    if (gp) glove(g, gp.x, gp.y, 1.1, { press: gp.press });
    const a = e - tk; if (a >= 0 && a < .4) { g.save(); g.strokeStyle = '#fff'; g.globalAlpha = 1 - a / .4; g.lineWidth = 8; g.beginPath(); g.roundRect(540 - 340 - a * 120, 1560 - 130 - a * 60, 680 + a * 240, 260 + a * 120, 40); g.stroke(); g.restore(); }
  }
  if (e < .2) { g.fillStyle = `rgba(255,255,255,${.5 * (1 - e / .2)})`; g.fillRect(0, 0, W, H); }
}

// ── main ──
export function renderFilm(g, t) {
  g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; g.globalCompositeOperation = 'source-over';
  const s = find(t);
  if (s.kind === 'end') { endCard(g, t); return; }
  if (s.kind === 'game') {
    const lt = t - s.t0, rs = retStart(s.id);
    renderGameTo(s.id, lt);
    if (t < rs) { g.drawImage(GC, 0, 0); }
    else {
      const u = clamp((t - rs) / RET), e = 1 - eio(u);
      stageFrame(g, t, e, drawScreenImage, { stamp: u >= 1 ? { ok: s.ok, lt: t - rs - RET } : null });
    }
  } else {
    const prev = PREV[s.id], next = NEXT[s.id], sw = switchT(s.id), pushT = s.t1 - PUSH;
    let screen, stp = null;
    if (t < sw) { renderGameTo(prev, t - S[prev].t0); stp = { ok: S[prev].ok, lt: t - retStart(prev) - RET }; }
    else renderGameTo(next, -1e-3);   // the next board, before its command word slams
    screen = drawScreenImage;
    const e = t >= pushT ? eio(clamp((t - pushT) / PUSH)) : 0;
    // the glove pokes the phone to start the next game
    const gp = gloveAt(t, pushT - .06, 640, 1420, { from: .7 });
    stageFrame(g, t, e, screen, { stamp: stp, glove: gp && e < .5 ? gp : null, noIdleGlove: !!gp, speedUp: s.kind === 'speed', dark: s.dark });
    if (s.kind === 'speed') {
      const lt = t - s.t0, pk = Math.max(0, 1 - ((lt / s.beat) % 1) * 4);
      command(g, 'SPEED UP!', lt, s.beat * 2.2, { noTag: true, y: 900, burst: P.green, drop: P.blue });
      if (pk > 0 && lt < s.beat * 2.5) { g.fillStyle = `rgba(255,255,255,${.12 * pk})`; g.fillRect(0, 0, W, H); }
    }
    if (s.dark) {   // lights cut to one top spot
      const gr = g.createRadialGradient(540, 820, 160, 540, 900, 1000); gr.addColorStop(0, 'rgba(0,0,0,0)'); gr.addColorStop(.55, 'rgba(0,0,0,.55)'); gr.addColorStop(1, 'rgba(0,0,0,.92)');
      g.fillStyle = gr; g.fillRect(0, 0, W, H);
      g.save(); g.globalCompositeOperation = 'lighter'; g.fillStyle = 'rgba(255,240,200,.08)'; g.beginPath(); g.moveTo(440, -20); g.lineTo(640, -20); g.lineTo(980, 1700); g.lineTo(100, 1700); g.closePath(); g.fill(); g.restore();
    }
  }
  // hook caption card, over everything
  caption(g, 'Harder than it looks!', t - CAP.t0, CAP.t1 - CAP.t0);
}
const CAP = { t0: 1.8, t1: 4.55 };

// ── events for the mixer (and the cue check) ──
export function events() {
  const ev = [], E = (t, type, x = {}) => ev.push({ t: +t.toFixed(4), type, ...x });
  for (const s of SEGS) if (s.kind === 'game') {
    E(s.t0, 'cmd', { id: s.id, style: s.style });
    if (s.id !== 'HOOK') E(s.t0 - PUSH, 'push');
    if (s.id !== 'G4') { E(retStart(s.id), 'return'); E(retStart(s.id) + RET, s.ok ? 'stamp_ok' : 'stamp_fail'); }
    for (const tp of G[s.id].taps) E(s.t0 + tp.k * s.beat, 'tap', { id: s.id, arrow: tp.id, style: s.style });
    for (const a of G[s.id].B.arrows) for (const e of a.ev) E(s.t0 + e.t, e.kind === 'escape' ? 'escape' : 'bump', { id: s.id, style: s.style, hero: !!a.hero, dur: e.dur });
    E(s.t0, 'fuse', { dur: s.beat * (s.id === 'G4' ? 7 : 4), id: s.id });
  }
  E(CR1, 'crack'); E(CR2, 'crack');
  E(S.SPEED.t0, 'speed'); E(S.DARK.t0, 'dark');
  E(at('g4TapHero'), 'bighit'); E(at('g4Clear'), 'cleared');
  E(S.END.t0, 'confetti'); E(at('endIcon'), 'icon'); E(at('endCta'), 'cta'); E(at('endBadge'), 'badge'); E(at('endTap'), 'badgetap');
  for (const id of ['S1', 'S2', 'SPEED', 'DARK']) E(S[id].t1 - PUSH - .06, 'poke');
  return ev.sort((a, b) => a.t - b.t);
}
// spoken lines: id → time the host says it (a hair after the stab)
export const VOICE = [
  { id: 'v_escape1', t: S.HOOK.t0 + .1 }, { id: 'v_tap', t: S.G1.t0 + .1 }, { id: 'v_slide', t: S.G2.t0 + .1 },
  { id: 'v_speed', t: S.SPEED.t0 + .1 }, { id: 'v_clear', t: S.G3.t0 + .1 }, { id: 'v_escape2', t: S.G4.t0 + .1 }, { id: 'v_download', t: at('endCta') + .1 },
];
export function srtCues() {
  const c = [
    [S.HOOK.t0, 1.8, 'ESCAPE!'], [CAP.t0, 4.0, 'Harder than it looks!'], [S.G1.t0, S.G1.t0 + 1.8, 'TAP IT!'], [S.G2.t0, S.G2.t0 + 1.8, 'SLIDE!'],
    [S.SPEED.t0, S.G3.t0, 'SPEED UP!'], [S.G3.t0, S.G3.t0 + 1.8, 'CLEAR!'], [S.G4.t0, S.G4.t0 + 1.8, 'ESCAPE!'], [at('endCta'), DUR, 'DOWNLOAD NOW!'],
  ];
  return c.map(([t0, t1, text]) => ({ t0: +t0.toFixed(3), t1: +t1.toFixed(3), text }));
}
// every text on screen at t, in frame pixels (for readcheck)
export function texts(t) {
  const out = [], s = find(t);
  if (t >= CAP.t0 && t <= CAP.t1) out.push({ id: 'cap', text: 'Harder than it looks!', x0: 140, y0: 1680, x1: 940, y1: 1790 });
  // which game frame is visible and with which camera e
  let gid = null, glt = 0, e = 1, inPhone = false;
  if (s.kind === 'game') { gid = s.id; glt = t - s.t0; const rs = retStart(s.id); if (t >= rs) { inPhone = true; e = 1 - eio(clamp((t - rs) / RET)); } }
  else if (s.kind !== 'end') { const sw = switchT(s.id); gid = t < sw ? PREV[s.id] : NEXT[s.id]; glt = t - S[gid].t0; inPhone = true; e = t >= s.t1 - PUSH ? eio(clamp((t - (s.t1 - PUSH)) / PUSH)) : 0; if (t >= sw) gid = null; }
  else if (t - s.t0 < s.beat) { gid = 'G4'; glt = t - S.G4.t0; inPhone = true; e = 0; }
  if (gid) {
    const sg = S[gid], hold = { HOOK: .6, G1: .62, G2: .55, G3: .45, G4: .5 }[gid];
    const p = cmdPose(sg.cmd, glt, hold);
    if (p && glt >= 0) {
      const w = p.big * sg.cmd.length * .66 * p.s, h = p.big * 1.1 * p.s;
      let a = [p.x - w / 2 - 20, p.y - h * .85], b = [p.x + w / 2 + 20, p.y + h * .25];
      if (inPhone) { a = g2f(a[0], a[1], e); b = g2f(b[0], b[1], e); }
      out.push({ id: 'cmd_' + gid, text: sg.cmd, x0: Math.max(0, a[0]), y0: Math.max(0, a[1]), x1: Math.min(W, b[0]), y1: Math.min(H, b[1]) });
    }
    if (gid === 'G2' && glt >= G.G2.bonkT) out.push({ id: 'blocked', text: 'BLOCKED!', x0: 300, y0: 1560, x1: 780, y1: 1640, pass: true });
    if (gid === 'G4' && glt >= G.G4.clearT) out.push({ id: 'cleared', text: 'CLEARED', x0: 60, y0: 900, x1: 1020, y1: 1080, pass: true });
  }
  if (s.kind === 'speed') { const lt = t - s.t0; if (lt < s.beat * 2.2 + .15) out.push({ id: 'speed', text: 'SPEED UP!', x0: 80, y0: 700, x1: 1000, y1: 960, pass: lt >= 0 }); }
  if (s.kind === 'end' && t - s.t0 >= 3 * s.beat) out.push({ id: 'cta', text: 'DOWNLOAD NOW!', x0: 60, y0: 1160, x1: 1020, y1: 1330 });
  if (s.kind !== 'game' && s.kind !== 'end') out.push({ id: 'lvl', text: 'LEVEL ' + lvlAt(t), x0: 760, y0: 60, x1: 1040, y1: 210, pass: true });
  return out;
}
