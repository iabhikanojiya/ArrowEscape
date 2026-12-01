# Arrow Escape — 20 s Google Ads spot (Microgame Frenzy)

1080×1920 (9:16), 24 fps, 20.0 s. English. Host shouts the command words (Kokoro TTS); command words and caption cards burned in, `subtitles_en.srt` alongside.

## 1. Three candidate structures

1. **Fail → train → win (chosen).** Open inside the real-looking game on a tangled board: the viewer's instinct tap is BLOCKED, a heart cracks. Three fast microgames, each in another medium, teach the rule (tap the free one, it slides out bends and all), lives run down to the last one, and the finale replays the *same* tangled board, this time solved, in neon, into the logo. Hook = a failure everyone recognises; ending echoes the opening; the lives counter is the stakes.
2. **One arrow's relay.** A single blue arrow escapes one board and lands as a piece of the next, through four media, until it lands in the app icon. Pretty, but no stakes and no "can you do it?" — weak for an install ad.
3. **Countdown to a cleared board.** A 10-second fuse over a packed board; every medium switch clears a chunk. Strong pace, but the hook is a timer, not the game's actual "aha", and the rule never gets shown.

Chosen: 1. It shows the real rule in the first 2 s, makes the viewer want to try, and pays off on the same board.

## 2. Logline and arc

A blue bent arrow is stuck behind a red one; after three rounds in three different worlds and with one heart left, the player frees it in the right order and the whole board escapes into the Arrow Escape logo.

- Setup (0–3 s): wrong tap, BLOCKED, 3 → 2 hearts. "Harder than it looks!"
- Turn (3–15.5 s): TAP IT! (crayon, win) · SLIDE! (pixel, bonk, 1 heart, blinking) · SPEED UP! · CLEAR! (riso, win) · lights cut to one spot · ESCAPE! (neon, the opening board, red first, then the hero → cascade).
- Ending (15.9–20 s): snap back to wide, icon springs out of the phone, "Get it on Google Play", the host's glove taps the badge.

## 3. Benchmark

Mobile puzzle-game ads that open on a fail state, and party-game "microgame" pacing (grammar only).
- Learn: a fail in the first second, one readable rule per screen, every cut on a beat, sound-off legibility, end card held ≥ 4 s with the store badge.
- Don't take: characters, UI frames, music, logos, fonts of any existing game or ad.

## 4. Home look and hero

- **Home stage**: deep navy `#121845` with a rotating sunburst (`#1a2260`), loud accents from the app icon: yellow `#FFD21F`, blue `#2E8BFF`, red `#FF3B3B`, green `#35D04A`. Success = green, fail = red (stamps, hearts only). Flat toon, 7 px ink outline `#0b0f2a`, one hard shadow.
- **Frame-within-the-frame**: a phone, centred, ~65 % of the width. Lives board (3 hearts) top left, LEVEL badge top right, the host below-right.
- **Host**: a big white cartoon glove (the "tapper"): bobs on every beat, pokes the phone to start each game, freezes dead in the last-life spot.
- **Hero**: the blue L-shaped arrow. Surviving marks in every medium: one 90° bend, a chevron head, signal blue (blue crayon, a blue pixel index, the blue riso plate, a blue neon tube).

## 5. Media (one per game)

| Game | Medium | Palette | Channel trick |
|---|---|---|---|
| Hook | the app's own look | white board, lavender dot grid, navy/blue/red/green arrows | clean vector, exact to the game |
| TAP IT! | wax crayon on paper | cream paper, wax blue/red/green/orange | alpha = pressure against paper tooth (noise-gated strokes) |
| SLIDE! | 8-bit pixel | 6-colour indexed palette, black ground | low-res buffer ×N nearest-neighbour, auto outline |
| CLEAR! | risograph | paper, fluoro pink + blue plates, overprint | two plates, multiply, halftone, misregistration |
| ESCAPE! | neon tubes | black wall, blue/red/green/yellow tubes | additive glow layers, tube core white |

## 6. Shot list

| # | t (s) | Framing / move | Why |
|---|---|---|---|
| 1 | 0.00–2.00 | Full-frame inside the game, command already slamming; glove taps the blue arrow | throw the viewer in: rule + failure in 2 s |
| 2 | 2.00–2.33 | Shrink game back into the phone (pull back) with ✗ stamp | scale: it was one screen on a show |
| 3 | 2.33–4.00 | Locked frontal home frame, heart cracks, caption card | the constant; stakes |
| 4 | 4.00–6.50 | Push into the screen; crayon TAP IT! | first win, the rule shown clean |
| 5 | 6.50–7.36 | Locked home, ✓ | breath |
| 6 | 7.36–9.50 | Push in; pixel SLIDE!, snake arrow bonks; instant ✗ | performed failure; last heart |
| 7 | 9.50–10.63 | Home: SPEED UP! banner, sunburst whips, camera punch | acceleration |
| 8 | 10.63–12.50 | Push in; riso CLEAR!, four taps on eighths | speed |
| 9 | 12.50–12.69 | Lights cut to one top spot, frame unchanged | last life |
| 10 | 12.69–15.50 | Push in; neon ESCAPE! on the opening board; silence; hero escapes; cascade on sixteenths | the payoff, signature shot |
| 11 | 15.50–20.00 | Snap back to wide; icon springs out of the phone; badge; glove taps badge | release, CTA |

Camera moves: push in, pull back, locked frontal, punch-in shake, snap to wide, scale spring. Signature shot: the neon cascade — the board you failed on empties in one breath.

## 7. Beat sheet / cue map (final, from `timeline.json`)

Tempo: 120 bpm (0–6.5 s) → 140 bpm (6.5–9.5 s) → 160 bpm (9.5–20 s). Character frame rate: on ones in the app look, 8 fps crayon, 12 fps pixel and riso, on ones in neon. Camera, transitions and the fuse always on ones. Push into the phone = last 0.25 s of each stage segment; return = 0.33 s.

| t (s) | Event | Sound |
|---|---|---|
| 0.00 | ESCAPE! slams over the app board | brass stab + crash, host "Escape!" at 0.10 |
| 1.50 / 1.63 | glove taps the blue arrow / it nudges into the yellow one: BLOCKED, red flash | tap, bonk + buzz, trombone fall |
| 1.80–4.55 | card "Harder than it looks!" | — |
| 2.00 / 2.33 | shrink into the phone / ✗ stamp | whoosh down, stamp + buzz |
| 2.50 | heart 3 → 2 cracks | glass crack |
| 3.69 / 3.75 | glove pokes the phone / push in | spring click, whoosh up |
| 4.00 | TAP IT! (crayon) | stab, host "Tap it!" at 4.14, xylophone from beat 2 |
| 5.00 | crayon arrow wriggles out | wax squeak, xylophone skip up |
| 6.00 / 6.33 | return / OK! | whoosh, stamp + ding |
| 7.36 | SLIDE! (pixel) | stab, host "Slide!", pulse arp |
| 8.21 / 8.36 | tap / snake bonks into red: BLOCKED! | bit-crushed bonk, falling pulse jingle |
| 9.07 / 9.31 / 9.40 | return / heart 2 → 1 (now blinking) / ✗ | glass crack, stamp |
| 9.07–9.50 | — | rising trumpet run |
| 9.50 | SPEED UP! banner, sunburst whips | stab + crash, host "Speed up!", reel whirr |
| 10.63 | CLEAR! (riso) | stab, host "Clear!" at 10.77 |
| 11.38, 11.56, 11.75, 11.94 | four taps, four arrows out, plate kick on each | paper thunks, vibes rising |
| 12.22 / 12.46 | return / OK! | stamp + ding |
| 12.50 | lights cut to one spot, glove frozen | groove stops, lights-off clunk, heartbeat |
| 12.88 | ESCAPE! (neon, the opening board) | stab, host "Escape!", tense kick + bass |
| 13.63 | yellow arrow escapes | neon zap |
| 13.65–14.37 | glove glides over the hero, hesitates | silence: heartbeats only |
| 14.38 | hero escapes — loudest hit, 55 % flash | full band back, double crash, saw chord, sub thump |
| 14.56, 14.66, 14.75, 14.84 | cascade on sixteenths | zaps rising |
| 15.13 | CLEARED sign flickers on | neon buzz, saw chord + arp |
| 15.88 | snap to wide, confetti arrows | A-major stab + crash, pops |
| 16.25 | app icon springs out, phone drops away | pop, glockenspiel sparkle |
| 17.00 | DOWNLOAD NOW! | stab, host "Download now!" at 17.10 |
| 17.38 | Google Play badge pops | pop |
| 18.13 | glove taps the badge | click, final brass chord rings to 20.0 |

## 8. Sound design table

| Section | Ambience bed | Main foley | Music |
|---|---|---|---|
| Hook | none | tap, bonk, buzz, stamp, glass crack | groove + brass stabs, 120 |
| TAP IT! | soft paper | wax squeaks | groove + toy-piano colour |
| SLIDE! | — | bit-crushed bonk | groove + pulse arp, 140 |
| SPEED UP! | — | reel whirr | brass run up, 160 |
| CLEAR! | — | stamp thunks | groove + vibes |
| Last life | room tone | heartbeat | silence, one held note |
| ESCAPE! | neon hum | zips | full band, crash |
| End card | — | click | resolving chord, sting |

Mix: voice ~10 dB over music, music ducked ~11 dB under voice, −14 LUFS.

## 9. Type

- Command words: Titan One, white, 12 px ink outline, coloured drop, burst behind, skewed −6°, slam over 3 frames, then shrink into a corner tag before the first action. SPEED UP! flies out instead.
- Caption card: Lilita One ~64 px on a rounded yellow card, ink outline, hard shadow, small speaker icon.
- In-game text uses the medium's own type (pixel: Press Start 2P; neon: tube lettering for CLEARED!).
- End card: the app icon itself (user's own artwork), Google's official "Get it on Google Play" badge, unaltered.
- `subtitles_en.srt`: the spoken commands and the caption card.
