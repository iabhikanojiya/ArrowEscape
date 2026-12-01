"""subtitles_en.srt from the timeline (the command words + the caption card; both are burned into the picture)."""
import json, os, subprocess, sys
D = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); LIB = os.environ['LIB']
TL = json.load(open(os.path.join(D, 'timeline.json'))); S = {s['id']: s for s in TL['segs']}; H = TL['hits']; DUR = TL['dur']
c = [(S['HOOK']['t0'], 1.8, 'ESCAPE!'), (1.8, 4.0, 'Harder than it looks!'), (S['G1']['t0'], S['G1']['t0'] + 1.8, 'TAP IT!'),
     (S['G2']['t0'], S['G2']['t0'] + 1.8, 'SLIDE!'), (S['SPEED']['t0'], S['G3']['t0'], 'SPEED UP!'), (S['G3']['t0'], S['G3']['t0'] + 1.8, 'CLEAR!'),
     (S['G4']['t0'], S['G4']['t0'] + 1.8, 'ESCAPE!'), (H['endCta'], DUR, 'DOWNLOAD NOW!')]
cues = [{'t0': round(a, 3), 't1': round(b, 3), 'text': t} for a, b, t in c]
p = os.path.join(D, 'out', 'cues.json'); json.dump(cues, open(p, 'w'), indent=1)
subprocess.run([os.path.join(LIB, '.venv/bin/python'), os.path.join(LIB, 'core/render/srt.py'), p, os.path.join(D, 'subtitles_en.srt')], check=True)
