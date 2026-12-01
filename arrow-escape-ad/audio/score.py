"""Original score for the Arrow Escape ad (Microgame Frenzy): pop-funk groove on the film's own tempo grid.
120 BPM E minor → 140 F# minor → 160 G# minor → end card A major.
Groove: sampled drum kit, synthesised pluck bass, brass stabs (trumpet + trombone staccato).
Colour per medium: glockenspiel (app hook), xylophone (crayon), pulse-wave arp (pixel), hard vibraphone (riso), detuned saw synth (neon).
Silences: the last-life spot (DARK) and the hover before the hero's tap; the loudest hit comes right after.
Run: $LIB/.venv/bin/python audio/score.py   (reads timeline.json) → audio/stems/*.wav, audio/score.json
"""
import sys, os, json
LIB = os.environ.get('LIB', os.path.expanduser('~/lemo-opuscar')); sys.path.insert(0, LIB)
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt
from core.audio import sampler as S
from core.audio.sfx import SR, add

HERE = os.path.dirname(os.path.abspath(__file__))
TL = json.load(open(os.path.join(HERE, '..', 'timeline.json')))
DUR = TL['dur']; N = int(round((DUR + .5) * SR))
SEG = {s['id']: s for s in TL['segs']}; HIT = TL['hits']
S.seed(5); RNG = np.random.default_rng(5)
STEMS = ['drums', 'bass', 'brass', 'color']
bus = {k: np.zeros((N, 2), np.float32) for k in STEMS}
CUES = []
def cue(name, t): CUES.append({'name': name, 't': round(float(t), 4)})
def put(b, x, t, g=1.0, pan=0.0): add(bus[b], np.asarray(x, np.float32), t, g, pan)
def lp(x, f, o=2): return sosfilt(butter(o, f, 'low', fs=SR, output='sos'), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, 'high', fs=SR, output='sos'), x)
def m(p): return S.midi(p) if isinstance(p, str) else p
def hz(p): return 440 * 2 ** ((m(p) - 69) / 12)
def tr(x):
    x = np.asarray(x); a = np.abs(x); i = int(np.argmax(a > .3 * a.max())); return x[max(0, i - int(.003 * SR)):]
def bt(sid, k): s = SEG[sid]; return s['t0'] + k * s['beat']

# ── sounds ──
def drum(var, t, v=.8, pan=0.0, g=1.0): put('drums', tr(S.hit('drum_kit', var, v)), t - .003, g, pan)
def pluck_bass(p, d, v=.9):
    n = int((d + .05) * SR); t = np.arange(n) / SR; f = hz(p); ph = 2 * np.pi * f * t
    body = sum(np.sin(k * ph) / k * np.exp(-t * (3 + k * 2.4)) for k in range(1, 12) if f * k < 8000)
    sub = np.sin(ph) * np.exp(-t * 2.5) * .8
    x = (body * .7 + sub) * np.minimum(1, (d + .05 - t) / .03).clip(0) * np.minimum(1, t / .002)
    return x * v * .5
def pulse(p, d, duty=.25, v=.5):
    n = int(d * SR); t = np.arange(n) / SR; ph = (hz(p) * t) % 1
    x = np.where(ph < duty, 1.0, -1.0) * np.exp(-t * 6) * np.minimum(1, (d - t) / .01).clip(0)
    x = np.round(x * 6) / 6                        # a little bit-crush
    return lp(x, 6000) * v * .35
def saw_stack(pitches, d, v=.6, cutoff=3500):
    n = int((d + .3) * SR); t = np.arange(n) / SR; x = np.zeros(n)
    for p in pitches:
        for det in (-.12, -.05, 0, .05, .12):
            f = hz(m(p) + det); x += ((f * t + RNG.random()) % 1 * 2 - 1)
    env = np.minimum(1, t / .005) * np.exp(-t * 1.6) * np.minimum(1, (d + .3 - t) / .3).clip(0)
    return lp(x * env, cutoff) / (len(pitches) * 5) * v * 2.2
def stab(t, chord, v=.85, d=.18):
    hi = chord
    for p in hi: put('brass', tr(S.note('trumpet_stac', p, d, v)), t - .003, .55, .15)
    put('brass', tr(S.note('trombone_stac', m(hi[0]) - 12, d, v)), t - .003, .7, -.15)
    put('brass', tr(S.note('alto_sax', hi[1], d, v * .8)), t - .003, .35, -.3)

# ── harmony per section (chord roots cycle every 2 beats) ──
KEYS = {
    'r1': [('E2', ['E4', 'G4', 'B4']), ('C2', ['E4', 'G4', 'C5']), ('D2', ['D4', 'F#4', 'A4']), ('B1', ['D#4', 'F#4', 'B4'])],
    'r2': [('F#2', ['F#4', 'A4', 'C#5']), ('D2', ['F#4', 'A4', 'D5']), ('E2', ['E4', 'G#4', 'B4']), ('C#2', ['F4', 'G#4', 'C#5'])],
    'r3': [('G#1', ['G#4', 'B4', 'D#5']), ('E2', ['G#4', 'B4', 'E5']), ('F#2', ['F#4', 'A#4', 'C#5']), ('D#2', ['G4', 'A#4', 'D#5'])],
    'end': [('A1', ['A4', 'C#5', 'E5']), ('F#2', ['F#4', 'A4', 'C#5']), ('D2', ['F#4', 'A4', 'D5']), ('E2', ['E4', 'G#4', 'B4'])],
}
SECT = {'HOOK': 'r1', 'S1': 'r1', 'G1': 'r1', 'S2': 'r2', 'G2': 'r2', 'SPEED': 'r3', 'G3': 'r3', 'DARK': 'r3', 'G4': 'r3', 'END': 'end'}
def chord_at(sid, k, gk):
    prog = KEYS[SECT[sid]]; return prog[(gk // 2) % len(prog)]

# ── groove: walk every beat of every segment ──
gk = 0
for s in TL['segs']:
    sid, b = s['id'], s['beat']
    for k in range(s['beats']):
        t = s['t0'] + k * b
        root, ch = chord_at(sid, k, gk)
        mode = 'full'
        if sid == 'DARK': mode = 'none'
        if sid == 'G4': mode = 'tense' if k < 2.75 else ('none' if k < 4 else 'full')
        if sid == 'G4' and k == 2: mode = 'tense'
        if sid == 'END' and k >= 7: mode = 'none'
        if mode == 'full':
            drum('kick', t, .9 if gk % 2 == 0 else .7) if gk % 2 == 0 or (k % 4 == 3) else None
            if gk % 2 == 1: drum('snare', t, .85, .05)
            for h in range(4):
                drum('hihat_closed' if not (h == 2 and gk % 4 == 3) else 'hihat_open', t + h * b / 4, [.55, .3, .45, .3][h], .3, .7)
            if gk % 2 == 0 and RNG.random() < .6: drum('snare', t + b * .75, .25, .05, .6)   # ghost
            put('bass', pluck_bass(root, b * .45), t, 1.0)
            put('bass', pluck_bass(m(root) + 12, b * .3, .7), t + b / 2, .9)
            if k % 2 == 1: put('bass', pluck_bass(m(root) + 7, b * .2, .6), t + b * .75, .8)
        elif mode == 'tense':
            drum('kick', t, .7); drum('hihat_closed', t + b / 2, .35, .3, .6)
            put('bass', pluck_bass(root, b * .9, .8), t, 1.0)
        gk += 1

# ── stabs on every command word, runs into the speed-up ──
for sid in ['HOOK', 'G1', 'G2', 'G3', 'G4']:
    s = SEG[sid]; root, ch = chord_at(sid, 0, 0); stab(s['t0'], ch, .9); cue('stab_' + sid, s['t0'])
    if sid == 'HOOK': drum('crash', s['t0'], .7, -.2, .6)
# rising brass run into SPEED UP (sixteenths at 140)
run = ['C#4', 'E4', 'F#4', 'G#4', 'A4', 'B4', 'C#5', 'D#5']
b2 = SEG['G2']['beat']; t0 = SEG['SPEED']['t0'] - len(run) * b2 / 4
for i, p in enumerate(run): put('brass', tr(S.note('trumpet_stac', p, .1, .6 + i * .04)), t0 + i * b2 / 4 - .003, .55, .1)
stab(SEG['SPEED']['t0'], ['G#4', 'B4', 'D#5'], 1.0, .3); drum('crash', SEG['SPEED']['t0'], .6, .2, .5); cue('speed', SEG['SPEED']['t0'])

# ── colour per medium ──
h = SEG['HOOK']                                    # app: glockenspiel twinkle, then a sour fall on the bonk
for i, p in enumerate(['E5', 'G5', 'B5', 'E6', 'D6', 'B5']):
    put('color', tr(S.note('glockenspiel', p, .3, .45)), h['t0'] + .5 + i * h['beat'] / 2 - .003, .5, .3)
for i, p in enumerate(['A#4', 'A4', 'G#4']): put('color', tr(S.note('trombone_stac', p, .18, .7)), HIT['hookBonk'] + .05 + i * .12, .55, -.2)
g1 = SEG['G1']                                     # crayon: xylophone tune, a skip up on the win
mel = ['E5', 'G5', 'B5', 'G5', 'A5', 'B5', 'D6', 'B5']
for i, p in enumerate(mel):
    if i >= 2: put('color', tr(S.note('xylophone', p, .2, .55)), g1['t0'] + i * g1['beat'] / 2 - .003, .6, .25)   # the word gets the first beat
for i, p in enumerate(['G5', 'B5', 'E6', 'G6']): put('color', tr(S.note('xylophone', p, .2, .7)), HIT['g1Tap'] + .25 + i * .09, .6, -.1)
g2 = SEG['G2']                                     # pixel: pulse arpeggio, then a falling fail jingle
arp = ['F#4', 'A4', 'C#5', 'F#5']
for i in range(4, int(2 * 4)): put('color', pulse(arp[i % 4], .1), g2['t0'] + i * g2['beat'] / 4, .9, .2)
for i, p in enumerate(['C#5', 'C5', 'B4', 'A#4']): put('color', pulse(p, .14 if i < 3 else .35, .5, .6), HIT['g2Bonk'] + .05 + i * .13, 1.0, 0)
g3 = SEG['G3']                                     # riso: vibes comping + a rising note on every tap
for i in range(2, 4): put('color', tr(S.note('vibraphone_hard', ['G#4', 'B4', 'D#5', 'B4'][i], .3, .5)), g3['t0'] + i * g3['beat'] / 2 - .003, .55, .2)
for i, k in enumerate(['g3Tap0', 'g3Tap1', 'g3Tap2', 'g3Tap3']):
    put('color', tr(S.note('vibraphone_hard', ['D#5', 'G#5', 'B5', 'D#6'][i], .4, .8)), HIT[k] - .003, .75, -.15 + i * .1)
g4 = SEG['G4']                                     # neon: the loudest hit, a saw chord, a zip up the cascade
cue('bighit', HIT['g4TapHero'])
put('color', saw_stack(['G#3', 'D#4', 'G#4', 'B4'], 1.0, 1.0, 5000), HIT['g4TapHero'], 1.0, 0)
stab(HIT['g4TapHero'], ['G#4', 'B4', 'D#5'], 1.0, .35); drum('crash', HIT['g4TapHero'], 1.0, -.3); drum('crash', HIT['g4TapHero'], .9, .3)
for i, k in enumerate(['g4c0', 'g4c1', 'g4c2', 'g4c3']): put('color', saw_stack([['G#5', 'B5', 'D#6', 'G#6'][i]], .15, .6, 6000), HIT[k], .9, -.3 + i * .2)
put('color', saw_stack(['E3', 'B3', 'E4', 'G#4'], .6, .7), HIT['g4Clear'], .8, 0)
for i in range(8): put('color', saw_stack([['G#4', 'D#5', 'B4', 'D#5'][i % 4]], .08, .35, 4500), HIT['g4Clear'] + .375 + i * g4['beat'] / 4, .7, .25)
e = SEG['END']                                     # end card: A major, glock sparkle on the icon, the final chord on the badge tap
stab(e['t0'], ['A4', 'C#5', 'E5'], 1.0, .25); drum('crash', e['t0'], 1.0, .2)
for i, p in enumerate(['A5', 'C#6', 'E6', 'A6']): put('color', tr(S.note('glockenspiel', p, .5, .6)), HIT['endIcon'] + i * .07 - .003, .6, .2)
stab(HIT['endCta'], ['A4', 'C#5', 'E5'], .8, .2)
tf = HIT['endTap']; cue('final', tf)
for p, inst, g in [('A4', 'trumpet', .45), ('C#5', 'trumpet', .4), ('E5', 'trumpet', .35), ('A3', 'trombone', .6), ('E4', 'horn', .5), ('A2', 'trombone', .5)]:
    put('brass', tr(S.note(inst, p, 1.6, .8)), tf - .003, g, RNG.uniform(-.3, .3))
put('bass', pluck_bass('A1', 1.6, 1.0), tf, 1.2)
drum('kick', tf, 1.0); drum('crash', tf, 1.0, -.2)
for i, p in enumerate(['E6', 'A6', 'C#7', 'E7']): put('color', tr(S.note('glockenspiel', p, 1.0, .5)), tf + .1 + i * .08 - .003, .45, .3)

# ── write stems ──
os.makedirs(os.path.join(HERE, 'stems'), exist_ok=True)
for k in STEMS:
    x = bus[k]
    if k in ('brass', 'color'): x = S.room(x, size=.35, mix=.16)
    sf.write(os.path.join(HERE, 'stems', k + '.wav'), x[:int(DUR * SR)], SR)
json.dump({'cues': CUES}, open(os.path.join(HERE, 'score.json'), 'w'), indent=1)
open(os.path.join(HERE, 'CREDITS_music.txt'), 'w').write('\n'.join(S.credits(['drum_kit', 'trumpet_stac', 'trombone_stac', 'alto_sax', 'glockenspiel', 'xylophone', 'vibraphone_hard', 'trumpet', 'trombone', 'horn'])) + '\n')
print('stems →', os.path.join(HERE, 'stems'), '| cues', len(CUES))
