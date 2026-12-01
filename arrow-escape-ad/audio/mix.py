"""Mix: score stems + foley (per medium, from events.json) + host voice → out/mix.wav
Run after: node core/render/events.mjs <project>, audio/score.py, audio/trim.py"""
import sys, os, json
LIB = os.environ.get('LIB', os.path.expanduser('~/lemo-opuscar')); sys.path.insert(0, LIB)
import numpy as np, soundfile as sf, soxr
from core.audio.sfx import SR, t_, env_exp, bp, lp, hp, norm, click, clack, whoosh, thump, ding, pop, heartbeat, add, compress, limit

HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
EV = json.load(open(os.path.join(ROOT, 'events.json'))); TL = json.load(open(os.path.join(ROOT, 'timeline.json')))
DUR = EV['dur']; N = int(DUR * SR); SEG = {s['id']: s for s in TL['segs']}; HIT = TL['hits']
rng = np.random.default_rng(9)
fx = np.zeros((N, 2)); vo = np.zeros((N, 2)); amb = np.zeros((N, 2))
def nz(d): return rng.standard_normal(len(t_(d)))
def env_ad(d, a=.005, tau=.1): x = env_exp(d, tau); n = int(a * SR); x[:n] *= np.linspace(0, 1, n) if n else 1; return x

# ── foley ──
def sweep(d, lo, hi, up=True):
    n = nz(d); out = np.zeros_like(n); step = 240
    for i in range(0, len(n), step):
        u = i / len(n); f = lo * (hi / lo) ** (u if up else 1 - u); s = bp(n[max(0, i - 1200):i + step], f * .7, min(f * 1.4, 20000))[-step:]; out[i:i + len(s)] = s
    return norm(out * np.sin(np.pi * t_(d) / d) ** 1.5)
def bonk():
    d = .35; tt = t_(d); f = 260 * (1 - .4 * tt / d)
    return norm(np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(d, .07) + lp(nz(d), 800) * env_exp(d, .01) * .6)
def buzz(d=.3):
    tt = t_(d); sq = np.sign(np.sin(2 * np.pi * 110 * tt)) + .5 * np.sign(np.sin(2 * np.pi * 117 * tt))
    return norm(lp(sq, 2400)) * np.minimum(1, (d - tt) / .03) * .7
def crush_bonk():
    x = bonk(); step = 6; x = np.repeat(x[::step], step)[:len(bonk())]; return norm(np.round(x * 8) / 8)
def wax_squeak(d=.6):
    tt = t_(d); x = bp(nz(d), 1500, 6000) * (.5 + .5 * np.abs(np.sin(2 * np.pi * 11 * tt)))
    f = np.linspace(900, 1300, len(tt)); saw = (np.cumsum(f) / SR) % 1 * 2 - 1
    return norm(x + bp(saw, 700, 3000) * .25) * np.sin(np.pi * tt / d)
def paper_thunk():
    d = .3; tt = t_(d); return norm(lp(nz(d), 1500) * env_exp(d, .02) + np.sin(2 * np.pi * 120 * tt) * env_exp(d, .05) * .7 + bp(nz(d), 2000, 6000) * env_exp(d, .04) * .3)
def zap(d=.36, up=True):
    tt = t_(d); f = np.geomspace(300, 2400, len(tt)) if up else np.geomspace(2400, 300, len(tt))
    saw = (np.cumsum(f) / SR) % 1 * 2 - 1; buzzv = np.sign(np.sin(2 * np.pi * 120 * tt)) * .3
    return norm(bp(saw + buzzv, 300, 7000)) * env_ad(d, .005, d * .5)
def glass_crack():
    d = .5; x = np.zeros(len(t_(d)))
    for k in range(10): s = int(k * .018 * SR); c = hp(nz(.03), 3500) * env_exp(.03, .004) * (1 - k / 12); x[s:s + len(c)] += c
    tt = t_(d); x += sum(np.sin(2 * np.pi * f * tt) * env_exp(d, .08) * a for f, a in [(4200, .2), (6100, .12)])
    return norm(x)
def spring_click():
    d = .25; tt = t_(d); return norm(hp(nz(d), 3000) * env_exp(d, .002) + np.sin(2 * np.pi * 3100 * tt) * env_exp(d, .03) * .5 + np.sin(2 * np.pi * 870 * tt * (1 + .02 * np.sin(2 * np.pi * 40 * tt))) * env_exp(d, .08) * .35)
def stamp_thunk(): d = .25; tt = t_(d); return norm(np.sin(2 * np.pi * 90 * tt) * env_exp(d, .05) + lp(nz(d), 2000) * env_exp(d, .012) * .8)
def sizzle(d):
    x = bp(nz(d), 2500, 7000) * .25; cr = (rng.random(len(x)) > .998).astype(float); cr = lp(cr * rng.standard_normal(len(x)), 6000) * 3
    e = np.minimum(1, t_(d) / .05) * np.minimum(1, (d - t_(d)) / .05); return (x + cr) * e
def neon_on():
    d = .5; tt = t_(d); x = np.sign(np.sin(2 * np.pi * 120 * tt)) * .4 + hp(nz(d), 4000) * .3
    gate = (np.floor(tt * 40) % 3 != 1) | (tt > .2); return norm(bp(x, 100, 6000) * gate * env_exp(d, .25))
def whirr(d):
    tt = t_(d); f = np.linspace(20, 60, len(tt)); clk = (np.sin(2 * np.pi * np.cumsum(f) / SR) > .95).astype(float)
    return norm(bp(clk + nz(d) * .05, 1500, 6000)) * np.sin(np.pi * tt / d)
def lights_off(): d = .5; tt = t_(d); return norm(lp(nz(d), 300) * env_exp(d, .05) + np.sin(2 * np.pi * 55 * tt) * env_exp(d, .12))

PAN = lambda x: (x / 1080 - .5) * 1.2
for e in EV['ev']:
    t, ty, st = e['t'], e['type'], e.get('style')
    if ty == 'tap': add(fx, click(1.3, 1.0), t, .55, .1)
    elif ty == 'bump':
        if st == 'pixel': add(fx, crush_bonk(), t + .06, .8); add(fx, buzz(.25), t + .1, .25)
        else: add(fx, bonk(), t + .05, .8); add(fx, buzz(.3), t + .08, .35)
    elif ty == 'escape':
        if st == 'app': add(fx, whoosh(.4), t, .3)
        elif st == 'crayon': add(fx, wax_squeak(min(.7, e['dur'])), t, .45)
        elif st == 'riso': add(fx, paper_thunk(), t + .02, .55, rng.uniform(-.3, .3)); add(fx, sweep(.3, 600, 3000), t, .2)
        elif st == 'neon': add(fx, zap(e['dur']), t, .45 if not e.get('hero') else .7, rng.uniform(-.4, .4))
    elif ty == 'push': add(fx, sweep(.28, 300, 4000, True), t, .35)
    elif ty == 'return': add(fx, sweep(.33, 400, 3000, False), t, .3)
    elif ty == 'stamp_ok': add(fx, stamp_thunk(), t, .6); add(fx, ding(), t + .02, .3)
    elif ty == 'stamp_fail': add(fx, stamp_thunk(), t, .6); add(fx, buzz(.3), t + .02, .3)
    elif ty == 'crack': add(fx, glass_crack(), t, .6, -.5)
    elif ty == 'poke': add(fx, spring_click(), t, .45, .3)
    elif ty == 'speed': add(fx, whirr(1.0), t, .35)
    elif ty == 'dark': add(fx, lights_off(), t, .7)
    elif ty == 'bighit': add(fx, thump(1.0, 50), t, .9); add(fx, sweep(.5, 200, 6000), t, .3)
    elif ty == 'cleared': add(fx, neon_on(), t, .45)
    elif ty == 'confetti':
        for k in range(10): add(fx, pop(.6 + rng.random() * .4), t + k * .03, .35, rng.uniform(-.7, .7))
    elif ty == 'icon': add(fx, pop(1.0), t, .55); add(fx, sweep(.35, 400, 2500), t - .05, .25)
    elif ty == 'badge': add(fx, pop(.8), t, .45)
    elif ty == 'badgetap': add(fx, click(1.0, 1.0), t, .7)
    elif ty == 'fuse': add(fx, sizzle(e['dur']), t, .12, -.2)
# heartbeat: the dark spot and the hover before the hero's tap
for t in [SEG['DARK']['t0'] + .08, 13.25, 13.95, 14.2]: add(fx, heartbeat(1.0), t, .8)
# ambience: paper under crayon, neon hum under the finale
g1 = SEG['G1']; add(amb, lp(np.random.default_rng(1).standard_normal(int((g1['t1'] - g1['t0']) * SR)), 900) * .02, g1['t0'], 1.0)
g4 = SEG['G4']; d = g4['t1'] - g4['t0']; tt = t_(d); add(amb, (np.sin(2 * np.pi * 60 * tt) * .5 + np.sin(2 * np.pi * 120 * tt) * .3 + hp(np.random.default_rng(2).standard_normal(len(tt)), 5000) * .05) * .05, g4['t0'], 1.0)

# ── voice ──
VO_T = {'v_escape1': SEG['HOOK']['t0'] + .1, 'v_tap': SEG['G1']['t0'] + .14, 'v_slide': SEG['G2']['t0'] + .1, 'v_speed': SEG['SPEED']['t0'] + .14,
        'v_clear': SEG['G3']['t0'] + .14, 'v_escape2': SEG['G4']['t0'] + .1, 'v_download': HIT['endCta'] + .1}
for vid, t in VO_T.items():
    x, sr = sf.read(os.path.join(HERE, 'vo', vid + '.wav'))
    if x.ndim > 1: x = x.mean(1)
    if sr != SR: x = soxr.resample(x, sr, SR)
    x = compress(norm(hp(x, 120)) * .9, .2, 4.0)
    x = x + hp(x, 2500) * .5   # presence lift so short words cut through brass
    add(vo, x, t, 1.0, 0)
json.dump([{'id': k, 't': round(v, 3)} for k, v in VO_T.items()], open(os.path.join(HERE, 'voice_times.json'), 'w'))

# ── music + ducking ──
mus = np.zeros((N, 2))
GAIN = {'drums': .9, 'bass': .8, 'brass': .75, 'color': .8}
for k, g in GAIN.items():
    x, sr = sf.read(os.path.join(HERE, 'stems', k + '.wav')); x = x[:N]; mus[:len(x)] += x * g
env = np.abs(vo).max(1); win = int(.06 * SR); env = np.convolve(env, np.ones(win) / win, 'same'); env = np.clip(env / (env.max() + 1e-9) * 4, 0, 1)
duckM = 10 ** (-14 * env / 20); duckF = 10 ** (-6 * env / 20)
def rms(x): return np.sqrt(np.mean(x[np.abs(x).max(1) > 1e-4] ** 2)) if (np.abs(x).max(1) > 1e-4).any() else 1
vo *= .9
music_db = 20 * np.log10(rms(mus) + 1e-9); voice_db = 20 * np.log10(rms(vo) + 1e-9)
vo *= 10 ** (((music_db + 10) - voice_db) / 20)          # voice ~10 dB above the music by RMS
mix = mus * duckM[:, None] + fx * duckF[:, None] * 1.1 + amb + vo
mix = limit(mix / (np.abs(mix).max() + 1e-9) * .9)
os.makedirs(os.path.join(ROOT, 'out'), exist_ok=True)
sf.write(os.path.join(ROOT, 'out', 'mix.wav'), mix.astype(np.float32), SR)
print('mix.wav', round(len(mix) / SR, 2), 's | music %.1f dB, voice %.1f dB (RMS, before gain)' % (music_db, voice_db))
