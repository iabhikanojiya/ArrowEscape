// Single source of truth: tempo grid + segments. Picture, score, foley and subtitles all read it.
const segs = [];
let T = 0;
function add(id, beats, bpm, extra = {}) {
  const b = 60 / bpm, beatT = [];
  for (let k = 0; k < beats; k++) beatT.push(T + k * b);
  segs.push({ id, t0: T, t1: T + beats * b, beats, bpm, beat: b, beatT, ...extra });
  T += beats * b;
}
// Round 1, 120 BPM
add('HOOK', 6, 120, { kind: 'game', style: 'app', cmd: 'ESCAPE!', ok: false, lvl: 1 });
add('S1', 2, 120, { kind: 'stage' });
add('G1', 5, 120, { kind: 'game', style: 'crayon', cmd: 'TAP IT!', ok: true, lvl: 2 });
// Round 2, 140 BPM
add('S2', 2, 140, { kind: 'stage' });
add('G2', 5, 140, { kind: 'game', style: 'pixel', cmd: 'SLIDE!', ok: false, lvl: 3 });
// Round 3, 160 BPM
add('SPEED', 3, 160, { kind: 'speed' });
add('G3', 5, 160, { kind: 'game', style: 'riso', cmd: 'CLEAR!', ok: true, lvl: 4 });
add('DARK', 1, 160, { kind: 'stage', dark: true });
add('G4', 8, 160, { kind: 'game', style: 'neon', cmd: 'ESCAPE!', ok: true, lvl: 5 });
add('END', 11, 160, { kind: 'end' });

export const SEGS = segs;
export const DUR = T;
export const S = Object.fromEntries(segs.map(s => [s.id, s]));
export const find = t => { for (const s of segs) if (t < s.t1) return s; return segs[segs.length - 1]; };
// absolute time of beat k (fractional ok) inside a segment
export const bt = (id, k) => { const s = S[id]; return s.t0 + k * s.beat; };
export const GAMES = segs.filter(s => s.kind === 'game');

// Picture hits, as [segment, beat]. The score and the mixer read the same table.
export const HIT = {
  hookTap: ['HOOK', 3], hookBonk: ['HOOK', 3.25], hookOut: ['HOOK', 4], hookCrack: ['HOOK', 5],
  g1Tap: ['G1', 2], g1Ok: ['G1', 4],
  g2Tap: ['G2', 2], g2Bonk: ['G2', 2.35], g2Out: ['G2', 4], g2Crack: ['S2', 0], // placeholder, set below
  speed: ['SPEED', 0],
  g3Tap0: ['G3', 2], g3Tap1: ['G3', 2.5], g3Tap2: ['G3', 3], g3Tap3: ['G3', 3.5], g3Out: ['G3', 4.25],
  dark: ['DARK', 0],
  g4TapRed: ['G4', 2], g4TapHero: ['G4', 4], g4c0: ['G4', 4.5], g4c1: ['G4', 4.75], g4c2: ['G4', 5], g4c3: ['G4', 5.25], g4Clear: ['G4', 6],
  endIcon: ['END', 1], endCta: ['END', 3], endBadge: ['END', 4], endTap: ['END', 6],
};
HIT.g2Crack = ['SPEED', -0.5]; // heart 2 → 1 cracks half a beat before SPEED UP (inside the G2 return)
export const at = name => bt(HIT[name][0], HIT[name][1]);
