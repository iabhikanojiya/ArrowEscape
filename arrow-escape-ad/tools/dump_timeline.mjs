import { SEGS, DUR, HIT, at } from '../timeline.js';
import { writeFileSync } from 'fs';
const hits = Object.fromEntries(Object.keys(HIT).map(k => [k, at(k)]));
writeFileSync(new URL('../timeline.json', import.meta.url), JSON.stringify({ dur: DUR, segs: SEGS, hits }, null, 1));
console.log('timeline.json', DUR.toFixed(3), 's');
