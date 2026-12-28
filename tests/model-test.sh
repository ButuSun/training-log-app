#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp entry/src/main/ets/model/Training.ets "$tmp/Training.mts"
node --experimental-strip-types --input-type=module - "$tmp/Training.mts" <<'JS'
import assert from 'node:assert/strict'
import { pathToFileURL } from 'node:url'
const m=await import(pathToFileURL(process.argv[2]).href)
assert.equal(m.dayKey(new Date(2026,11,27)),'2026-12-27')
assert.equal(m.monthCells(2026,11).indexOf(1),1)
assert.equal(m.monthCells(2024,1).filter(Boolean).length,29)
assert.equal(m.monthCells(2026,11).length%7,0)
const first={date:'2026-12-27',note:'remote',exercises:[{name:'深蹲',weight:50,reps:8,sets:3,rpe:null,note:''}]}
assert.equal(m.volume(first),1200)
const second={date:first.date,note:'local',exercises:[]}
const other={date:'2026-12-26',note:'other',exercises:[]}
assert.deepEqual(m.mergeHistory([first,other],[second]),[other,second])
assert.deepEqual(m.mergeHistory([first],[]),[first])
assert.equal(m.PLAN_A.length,4)
assert.equal(m.PLAN_B.length,4)
console.log('9 model assertions passed (Node type stripping, not ArkTS compilation)')
JS
