"""Cut single-word commands at the pause after the first word (TTS adds a vowel tail to lone words)."""
import json, os, sys, numpy as np, soundfile as sf
D = os.path.dirname(os.path.abspath(__file__))
lines = json.load(open(os.path.join(D, 'lines_raw.json')))
os.makedirs(os.path.join(D, 'vo'), exist_ok=True)
out = []
for l in lines:
    x, sr = sf.read(os.path.join(D, 'raw', l['id'] + '.wav'))
    if x.ndim > 1: x = x.mean(1)
    if l.get('cut'):
        hop = int(.02 * sr); rms = np.array([np.sqrt(np.mean(x[i:i + hop] ** 2)) for i in range(0, len(x) - hop, hop)]); m = rms.max()
        on = int(np.argmax(rms > .4 * m)); cut = None
        for i in range(on + 1, len(rms)):
            if rms[i] < .12 * m: cut = i; break
        if cut is None: sys.exit('no pause in ' + l['id'])
        if l.get('cut_at'): cut = int(l['cut_at'] * sr) // hop
        n = cut * hop; x = x[:n].copy(); f = int(.015 * sr); x[-f:] *= np.linspace(1, 0, f)
    sf.write(os.path.join(D, 'vo', l['id'] + '.wav'), x, sr)
    out.append({'id': l['id'], 'text': l['text'].split('!')[0] + '!' if l.get('cut') else l['text'], 'dur': round(len(x) / sr, 3)})
    print(l['id'], round(len(x) / sr, 3))
json.dump(out, open(os.path.join(D, 'lines.json'), 'w'), indent=1)
