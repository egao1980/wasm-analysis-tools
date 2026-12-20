import fs from 'node:fs';
import assert from 'node:assert/strict';
import {compare,counterexamples} from './replay.mjs';
const corpus=JSON.parse(fs.readFileSync(new URL('./example.json',import.meta.url)));
const csv=fs.readFileSync(process.argv[2]+'/work/verdicts.csv','utf8');
const regressions=counterexamples(csv);
assert.equal(regressions.length,1);
assert.ok(csv.includes('original-good,equivalent,'));
console.log('original-good verified');
for(const {id,words} of regressions){
 const run=compare(corpus,id);
 assert.equal(run(),null);
 const diff=run(words);
 assert.ok(diff);
 console.log(id,words.join(' '),diff.join(' '));
}
