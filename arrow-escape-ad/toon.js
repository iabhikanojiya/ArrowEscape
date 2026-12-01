// Home look: flat toon, thick ink outline, one hard-edged shadow. Palette from the Arrow Escape icon.
export const P = {
  ink: '#0b0f2a', navy: '#121845', navy2: '#1a2260', navyL: '#26307a',
  yellow: '#FFD21F', yellowD: '#E0A400', blue: '#2E8BFF', blueD: '#1462cc',
  red: '#FF3B3B', redD: '#c41f2a', green: '#35D04A', greenD: '#1e9e3a',
  white: '#ffffff', cream: '#fff6de', gray: '#9aa3c2',
};
export const K = { g: null, s: 1, lw: 7 };
export const setCtx = g => { K.g = g; };
export const lw = (px = K.lw) => px / K.s;

export function part(path, fill, shade, o = {}) {
  const g = K.g, sh = o.sh ?? 9;
  g.save();
  g.beginPath(); path(g); g.fillStyle = shade || fill; g.fill();
  if (shade) {
    g.save(); g.clip();
    g.translate(-(o.shx ?? sh) / K.s, -(o.shy ?? sh) / K.s);
    g.beginPath(); path(g); g.fillStyle = fill; g.fill();
    g.restore();
  }
  if (o.stroke !== false) { g.beginPath(); path(g); g.lineWidth = lw(o.lw); g.strokeStyle = o.stroke || P.ink; g.lineJoin = 'round'; g.lineCap = 'round'; g.stroke(); }
  g.restore();
}
export const circ = (x, y, r) => g => g.arc(x, y, r, 0, Math.PI * 2);
export const ell = (x, y, rx, ry, rot = 0) => g => g.ellipse(x, y, Math.abs(rx), Math.abs(ry), rot, 0, Math.PI * 2);
export const rrect = (x, y, w, h, r) => g => g.roundRect(x, y, w, h, r);
export const poly = pts => g => { g.moveTo(pts[0][0], pts[0][1]); for (let i = 1; i < pts.length; i++) g.lineTo(pts[i][0], pts[i][1]); g.closePath(); };
export function line(pts, px, col = P.ink, cap = 'round') {
  const g = K.g; g.save(); g.beginPath(); g.moveTo(pts[0][0], pts[0][1]);
  for (let i = 1; i < pts.length; i++) g.lineTo(pts[i][0], pts[i][1]);
  g.lineWidth = lw(px); g.strokeStyle = col; g.lineCap = cap; g.lineJoin = 'round'; g.stroke(); g.restore();
}
export function outlined(g, txt, x, y, o = {}) {
  g.save();
  g.font = o.font || '80px Titan'; g.textAlign = o.align || 'center'; g.textBaseline = o.base || 'alphabetic';
  g.lineJoin = 'round'; g.miterLimit = 2;
  if (o.shadow) { g.fillStyle = o.shadow; g.strokeStyle = o.shadow; g.lineWidth = o.lw || 10; const [dx, dy] = o.sd || [0, 8]; g.strokeText(txt, x + dx, y + dy); g.fillText(txt, x + dx, y + dy); }
  if (o.lw !== 0) { g.strokeStyle = o.stroke || P.ink; g.lineWidth = o.lw || 10; g.strokeText(txt, x, y); }
  g.fillStyle = o.fill || P.white; g.fillText(txt, x, y);
  g.restore();
}
// Heart path centred on (0,0), radius ~r
export const heart = r => g => {
  g.moveTo(0, r * .95);
  g.bezierCurveTo(-r * 1.25, r * .1, -r * 1.05, -r * .95, -r * .5, -r * .95);
  g.bezierCurveTo(-r * .2, -r * .95, 0, -r * .7, 0, -r * .45);
  g.bezierCurveTo(0, -r * .7, r * .2, -r * .95, r * .5, -r * .95);
  g.bezierCurveTo(r * 1.05, -r * .95, r * 1.25, r * .1, 0, r * .95);
  g.closePath();
};
