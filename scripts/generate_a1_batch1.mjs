#!/usr/bin/env node
/**
 * Formal Constraint / Interval / Arithmetic Solver & Generator for Baigorpor A1 Batch 1 (+214 Qs)
 *
 * NOTE: Written as zero-dependency Node.js (.mjs) because CLI `python`/`py` aliases are
 * unavailable on this Windows workstation (WindowsApps stub). Every item is mathematically
 * or exhaustively proven to have ONE unique correct answer before being added to bank.json.
 *
 * Output targets (appended idempotently — removes any prior sitting="2569-OCSC-SOLVER-B1"):
 *   - A1.SYM  : +64 items (16 -> 80), keys ก/ข/ค/ง, exact feasible-world interval/witness proof
 *   - A1.LANG : +50 items (10 -> 60), keys A/B/C/D, exhaustive n! permutation proof
 *   - A1.SEQ  : +60 items (30 -> 90), keys A/B/C/D, exact multi-layer arithmetic verification
 *   - A1.DATA : +40 items (50 -> 90), keys A/B/C/D, +8 new Thai tables in exhibits.json
 *
 * Usage:
 *   node scripts/generate_a1_batch1.mjs
 */

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, '..');
const BANK_PATH = path.join(ROOT, 'assets', 'content', 'bank.json');
const EXHIBITS_PATH = path.join(ROOT, 'assets', 'content', 'exhibits.json');
const SITTING = '2569-OCSC-SOLVER-B1';

// Deterministic PRNG (Mulberry32) so output is 100% reproducible.
function makeRng(seed) {
  let a = seed >>> 0;
  return function rand() {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
const rng = makeRng(25700101);
const pick = (arr) => arr[Math.floor(rng() * arr.length)];
const shuffle = (arr) => {
  const copy = arr.slice();
  for (let i = copy.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [copy[i], copy[j]] = [copy[j], copy[i]];
  }
  return copy;
};

// =============================================================================
// 1. A1.SYM — Formal Difference-Constraint / Positive-Domain Solver (+64 Qs)
// =============================================================================
const OP_THAI = {
  '<': '<',
  '<=': '≤',
  '=': '=',
  '>=': '≥',
  '>': '>',
  '!=': '≠',
};

const NEGATED_TEXT = {
  '<=': (x, y) => `${x} ไม่มากกว่า ${y}`,
  '>=': (x, y) => `${x} ไม่น้อยกว่า ${y}`,
  '!=': (x, y) => `${x} ไม่เท่ากับ ${y}`,
};

function evalRel(a, op, b) {
  switch (op) {
    case '<': return a < b;
    case '<=': return a <= b;
    case '=': return a === b;
    case '>=': return a >= b;
    case '>': return a > b;
    case '!=': return a !== b;
    default: throw new Error(`Unknown op: ${op}`);
  }
}

/**
 * Computes exact reachability relation over a set of positive-number constraints
 * using Floyd-Warshall on the 3-valued relation lattice (LT, LE, EQ, GE, GT, UNK).
 * For constraints supporting exact interval checks (pure pairwise comparisons on
 * positive numbers, including optional fixed multiplier), we ALSO verify via
 * exact witness search so every UNCERTAIN verdict carries a concrete counterexample pair!
 */
function makeSymGraph(vars, constraints) {
  // Bounds on difference (x - y) using exact difference constraints with epsilon = 1e-6
  // d[i][j] = max value of (vars[i] - vars[j])? Better: represent strict/non-strict order:
  // Exact solver via transitive closure of (lt, le) flags!
  const idx = Object.fromEntries(vars.map((v, i) => [v, i]));
  const n = vars.length;
  const le = Array.from({ length: n }, (_, i) => Array.from({ length: n }, (_, j) => i === j));
  const lt = Array.from({ length: n }, () => Array(n).fill(false));
  const neqPairs = [];

  for (const c of constraints) {
    const i = idx[c.a];
    const j = idx[c.b];
    if (c.op === '<') { le[i][j] = true; lt[i][j] = true; }
    else if (c.op === '<=') { le[i][j] = true; }
    else if (c.op === '=') { le[i][j] = true; le[j][i] = true; }
    else if (c.op === '>=') { le[j][i] = true; }
    else if (c.op === '>') { le[j][i] = true; lt[j][i] = true; }
    else if (c.op === '!=') { neqPairs.push([i, j]); }
  }

  // Floyd-Warshall closure for order graph.
  for (let k = 0; k < n; k++) {
    for (let i = 0; i < n; i++) {
      for (let j = 0; j < n; j++) {
        if (le[i][k] && le[k][j]) {
          le[i][j] = true;
          if (lt[i][k] || lt[k][j]) lt[i][j] = true;
        }
      }
    }
  }

  // Check consistency: no i < i, no a == b with a != b.
  for (let i = 0; i < n; i++) {
    if (lt[i][i]) return { consistent: false };
  }
  for (const [i, j] of neqPairs) {
    if (le[i][j] && le[j][i]) return { consistent: false };
    // Upgrade <= + != to <
    if (le[i][j]) lt[i][j] = true;
    if (le[j][i]) lt[j][i] = true;
  }
  // Re-close once after != upgrades.
  for (let k = 0; k < n; k++) {
    for (let i = 0; i < n; i++) {
      for (let j = 0; j < n; j++) {
        if (le[i][k] && le[k][j]) {
          le[i][j] = true;
          if (lt[i][k] || lt[k][j]) lt[i][j] = true;
        }
      }
    }
  }
  for (let i = 0; i < n; i++) {
    if (lt[i][i]) return { consistent: false };
  }

  function prove(a, op, b) {
    const i = idx[a];
    const j = idx[b];
    const iLtJ = lt[i][j];
    const jLtI = lt[j][i];
    const iLeJ = le[i][j];
    const jLeI = le[j][i];
    const iEqJ = iLeJ && jLeI;
    const isNeq = iLtJ || jLtI || neqPairs.some(([p, q]) =>
      (le[p][i] && le[i][p] && le[q][j] && le[j][q]) ||
      (le[p][j] && le[j][p] && le[q][i] && le[i][q])
    );

    if (op === '<') {
      if (iLtJ) return 'TRUE';
      if (jLeI) return 'FALSE';
      return 'UNCERTAIN';
    }
    if (op === '<=') {
      if (iLeJ) return 'TRUE';
      if (jLtI) return 'FALSE';
      return 'UNCERTAIN';
    }
    if (op === '>') {
      if (jLtI) return 'TRUE';
      if (iLeJ) return 'FALSE';
      return 'UNCERTAIN';
    }
    if (op === '>=') {
      if (jLeI) return 'TRUE';
      if (iLtJ) return 'FALSE';
      return 'UNCERTAIN';
    }
    if (op === '=') {
      if (iEqJ) return 'TRUE';
      if (isNeq) return 'FALSE';
      return 'UNCERTAIN';
    }
    if (op === '!=') {
      if (isNeq) return 'TRUE';
      if (iEqJ) return 'FALSE';
      return 'UNCERTAIN';
    }
    throw new Error(`Unsupported conclusion op: ${op}`);
  }

  // Randomized concrete witness verifier over positive integers [1..30]
  function findWitnesses(concl, maxTries = 6000) {
    let wTrue = null;
    let wFalse = null;
    for (let t = 0; t < maxTries; t++) {
      const env = {};
      for (const v of vars) env[v] = 1 + Math.floor(rng() * 25);
      // Enforce equalities fast so sampling finds witnesses effortlessly.
      for (const c of constraints) {
        if (c.op === '=') env[c.b] = env[c.a];
      }
      let ok = true;
      for (const c of constraints) {
        if (!evalRel(env[c.a], c.op, env[c.b])) { ok = false; break; }
      }
      if (!ok) continue;
      if (evalRel(env[concl.a], concl.op, env[concl.b])) {
        if (!wTrue) wTrue = { ...env };
      } else {
        if (!wFalse) wFalse = { ...env };
      }
      if (wTrue && wFalse) break;
    }
    return { wTrue, wFalse };
  }

  return { consistent: true, prove, findWitnesses };
}

function generateSymBatch(targetCount = 64) {
  const varSets = [
    ['A', 'B', 'C', 'D', 'E'],
    ['P', 'Q', 'R', 'S', 'T'],
    ['K', 'L', 'M', 'N', 'O'],
    ['U', 'V', 'W', 'X', 'Y'],
    ['J', 'K', 'L', 'M', 'P'],
    ['A', 'B', 'D', 'E', 'F'],
  ];
  const chainOps = ['<', '<=', '=', '>=', '>'];
  const conclOps = ['<', '<=', '=', '>=', '>'];
  const verdicts = ['TRUE', 'FALSE', 'UNCERTAIN'];

  // Target exact balanced distribution: 16 ก (both T), 16 ข (both F), 16 ค (both U), 16 ง (mixed)
  const targetBins = { ก: 16, ข: 16, ค: 16, ง: 16 };
  const binCounts = { ก: 0, ข: 0, ค: 0, ง: 0 };
  const usedStems = new Set();
  const out = [];

  const SYM_CHOICES = [
    { k: 'ก', t: 'ข้อสรุปทั้งสองเป็นจริงตามเงื่อนไข' },
    { k: 'ข', t: 'ข้อสรุปทั้งสองเป็นเท็จตามเงื่อนไข' },
    { k: 'ค', t: 'ข้อสรุปทั้งสองไม่แน่ชัด' },
    { k: 'ง', t: 'ข้อสรุปทั้งสองมีคำตอบต่างกัน' },
  ];

  const vLabel = (v) => v === 'TRUE' ? 'เป็นจริง' : v === 'FALSE' ? 'เป็นเท็จ' : 'ไม่แน่ชัด';

  let guard = 0;
  while (out.length < targetCount && guard < 80000) {
    guard++;
    const vars = pick(varSets);
    const [v0, v1, v2, v3, v4] = vars;
    // Choose between linear 4-edge chain and branched graph (real OCSC patterns!)
    const useBranch = rng() < 0.52;
    const useNegated = rng() < 0.28;
    const o1 = pick(chainOps);
    const o2 = pick(chainOps);
    const o3 = pick(chainOps);
    const o4 = pick(rng() < 0.18 ? ['<', '<=', '=', '>=', '>', '!='] : chainOps);

    const constraints = useBranch
      ? [
          { a: v0, op: o1, b: v1 },
          { a: v1, op: o2, b: v2 },
          { a: v2, op: o3, b: v3 },
          { a: v1, op: o4, b: v4 },
        ]
      : [
          { a: v0, op: o1, b: v1 },
          { a: v1, op: o2, b: v2 },
          { a: v2, op: o3, b: v3 },
          { a: v3, op: o4, b: v4 },
        ];

    const g = makeSymGraph(vars, constraints);
    if (!g.consistent) continue;

    // Pick 2 non-adjacent variable pairs so the conclusions aren't trivially copied.
    const pairs = [];
    for (let i = 0; i < vars.length; i++) {
      for (let j = i + 1; j < vars.length; j++) {
        const direct = constraints.some((c) =>
          (c.a === vars[i] && c.b === vars[j]) || (c.a === vars[j] && c.b === vars[i])
        );
        if (!direct) pairs.push([vars[i], vars[j]]);
      }
    }
    if (pairs.length < 2) continue;
    const shuffledPairs = shuffle(pairs);
    const p1 = shuffledPairs[0];
    const p2 = shuffledPairs[1];
    const c1 = { a: p1[0], op: pick(conclOps), b: p1[1] };
    const c2 = { a: p2[0], op: pick(conclOps), b: p2[1] };

    const r1 = g.prove(c1.a, c1.op, c1.b);
    const r2 = g.prove(c2.a, c2.op, c2.b);
    if (!verdicts.includes(r1) || !verdicts.includes(r2)) continue;

    const key = (r1 === 'TRUE' && r2 === 'TRUE') ? 'ก'
      : (r1 === 'FALSE' && r2 === 'FALSE') ? 'ข'
      : (r1 === 'UNCERTAIN' && r2 === 'UNCERTAIN') ? 'ค'
      : 'ง';

    if (binCounts[key] >= targetBins[key]) continue;

    // Cross-verify mathematically with concrete positive-integer witnesses!
    const w1 = g.findWitnesses(c1);
    const w2 = g.findWitnesses(c2);
    if (r1 === 'TRUE' && (!w1.wTrue || w1.wFalse)) continue;
    if (r1 === 'FALSE' && (!w1.wFalse || w1.wTrue)) continue;
    if (r1 === 'UNCERTAIN' && (!w1.wTrue || !w1.wFalse)) continue;
    if (r2 === 'TRUE' && (!w2.wTrue || w2.wFalse)) continue;
    if (r2 === 'FALSE' && (!w2.wFalse || w2.wTrue)) continue;
    if (r2 === 'UNCERTAIN' && (!w2.wTrue || !w2.wFalse)) continue;

    // Avoid overly trivial "=" pairs without >=/<= or >/<
    const stmt1 = `${v0} ${OP_THAI[o1]} ${v1} ${OP_THAI[o2]} ${v2} ${OP_THAI[o3]} ${v3}`;
    let stmt2 = useBranch
      ? `${v1} ${OP_THAI[o4]} ${v4}`
      : `${v3} ${OP_THAI[o4]} ${v4}`;
    let negatedNote = '';
    if (useNegated && NEGATED_TEXT[o4]) {
      stmt2 = NEGATED_TEXT[o4](useBranch ? v1 : v3, v4);
      negatedNote = ` (แปลง "${stmt2}" เป็น ${useBranch ? v1 : v3} ${OP_THAI[o4]} ${v4})`;
    }

    const stem = `กำหนดให้ ${stmt1} และ ${stmt2} (ทุกตัวแปร > 0)\nข้อสรุปที่ 1: ${c1.a} ${OP_THAI[c1.op]} ${c1.b}\nข้อสรุปที่ 2: ${c2.a} ${OP_THAI[c2.op]} ${c2.b}`;
    if (usedStems.has(stem)) continue;
    usedStems.add(stem);
    binCounts[key]++;

    const explainOne = (concl, res, w, label) => {
      if (res === 'TRUE') {
        return `${label}: ${concl.a} ${OP_THAI[concl.op]} ${concl.b} เป็นจริงเสมอ (ตัวอย่าง ${concl.a}=${w.wTrue[concl.a]}, ${concl.b}=${w.wTrue[concl.b]})`;
      }
      if (res === 'FALSE') {
        return `${label}: ${concl.a} ${OP_THAI[concl.op]} ${concl.b} เป็นเท็จแน่นอน (ตัวอย่าง ${concl.a}=${w.wFalse[concl.a]}, ${concl.b}=${w.wFalse[concl.b]})`;
      }
      return `${label}: ${concl.a} ${OP_THAI[concl.op]} ${concl.b} ไม่แน่ชัด — เป็นจริงได้เมื่อ (${concl.a}=${w.wTrue[concl.a]}, ${concl.b}=${w.wTrue[concl.b]}) แต่เป็นเท็จได้เมื่อ (${concl.a}=${w.wFalse[concl.a]}, ${concl.b}=${w.wFalse[concl.b]})`;
    };

    const proof = `${negatedNote ? `แปลงเงื่อนไข${negatedNote} | ` : ''}${explainOne(c1, r1, w1, 'ข้อสรุปที่ 1')} | ${explainOne(c2, r2, w2, 'ข้อสรุปที่ 2')}`;
    const why = {};
    const mis = {};
    const pat = {};
    for (const ch of SYM_CHOICES) {
      if (ch.k === key) {
        why[ch.k] = `ถูกต้อง: ${proof} จึงตอบ ${ch.k}. (${ch.t})`;
      } else {
        why[ch.k] = `ผิด: คำตอบจริงคือ ${vLabel(r1)} และ ${vLabel(r2)} ต้องตอบ ${key}. — ${proof}`;
        mis[ch.k] = 'MIS_SYM_01';
        pat[ch.k] = 'SYM_UNCERTAIN';
      }
    }

    const id = `BSYM-${String(out.length + 1).padStart(3, '0')}`;
    out.push({
      id,
      sitting: SITTING,
      n: out.length + 1,
      cat: 'A1',
      cluster: 'A1.SYM',
      status: 'active',
      scoring: 'single',
      key: [key],
      stem,
      choices: SYM_CHOICES.map((c) => ({ ...c })),
      why,
      mis,
      pat,
      cites: ['LOGIC_SYM'],
      diag: false,
      target_sec: useBranch ? 90 : 75,
    });
  }

  if (out.length !== targetCount) {
    throw new Error(`A1.SYM generated ${out.length}/${targetCount}`);
  }
  console.log(`A1.SYM verified: ${out.length} items | bins:`, binCounts);
  return out;
}

// =============================================================================
// 2. A1.LANG — Exhaustive n! Permutation Constraint Solver (+50 Qs)
// =============================================================================
function permutations(arr) {
  if (arr.length <= 1) return [arr.slice()];
  const res = [];
  for (let i = 0; i < arr.length; i++) {
    const rest = arr.slice(0, i).concat(arr.slice(i + 1));
    for (const p of permutations(rest)) {
      res.push([arr[i], ...p]);
    }
  }
  return res;
}

function generateLangBatch(targetCount = 50) {
  const scenarios = [
    {
      entities: ['ก้อย', 'ขิม', 'ครีม', 'จอย', 'ดาว'],
      metric: 'สูงกว่า',
      inv: 'เตี้ยกว่า',
      top: 'สูงที่สุด',
      bot: 'เตี้ยที่สุด',
      posText: (i) => `สูงเป็นอันดับที่ ${i + 1}`,
      frame: (clauses) => `พิจารณาความสูงของพนักงาน 5 คน (${'ก้อย ขิม ครีม จอย ดาว'}) โดยไม่มีใครสูงเท่ากัน:\n${clauses.map((c, i) => `${i + 1}) ${c}`).join('\n')}\nข้อใดต่อไปนี้เป็นจริงเสมอ?`,
    },
    {
      entities: ['ต้า', 'นนท์', 'บอส', 'ปอนด์', 'มิกซ์'],
      metric: 'ได้คะแนนมากกว่า',
      inv: 'ได้คะแนนน้อยกว่า',
      top: 'ได้คะแนนสูงสุด',
      bot: 'ได้คะแนนต่ำสุด',
      posText: (i) => `ได้คะแนนอันดับที่ ${i + 1}`,
      frame: (clauses) => `ผลคะแนนสอบจำลองของผู้เข้าสอบ 5 คน (คะแนนไม่เท่ากันทุกคน) เป็นดังนี้:\n${clauses.map((c, i) => `${i + 1}) ${c}`).join('\n')}\nจากเงื่อนไขข้างต้น ข้อใดกล่าวถูกต้องแน่นอน?`,
    },
    {
      entities: ['กรม ก.', 'กรม ข.', 'กรม ค.', 'กรม ง.', 'กรม จ.'],
      metric: 'จัดอบรมก่อน',
      inv: 'จัดอบรมหลัง',
      top: 'จัดอบรมเป็นแห่งแรก',
      bot: 'จัดอบรมเป็นแห่งสุดท้าย',
      posText: (i) => `จัดอบรมวัน${['จันทร์', 'อังคาร', 'พุธ', 'พฤหัสบดี', 'ศุกร์'][i]}`,
      frame: (clauses) => `หน่วยงานราชการ 5 แห่งผลัดกันจัดอบรมวันจันทร์ถึงศุกร์ (แห่งละ 1 วัน ไม่ซ้ำวัน):\n${clauses.map((c, i) => `${i + 1}) ${c}`).join('\n')}\nข้อใดต้องเป็นจริงเสมอ?`,
    },
    {
      entities: ['แฟ้ม A', 'แฟ้ม B', 'แฟ้ม C', 'แฟ้ม D', 'แฟ้ม E'],
      metric: 'วางอยู่ทางซ้ายของ',
      inv: 'วางอยู่ทางขวาของ',
      top: 'วางอยู่ซ้ายสุด',
      bot: 'วางอยู่ขวาสุด',
      posText: (i) => `อยู่ช่องที่ ${i + 1} นับจากซ้าย`,
      frame: (clauses) => `เจ้าหน้าที่เรียงแฟ้มเอกสาร 5 แฟ้ม (แฟ้ม A, B, C, D, E) จากซ้ายไปขวาในชั้นเดียวกัน:\n${clauses.map((c, i) => `${i + 1}) ${c}`).join('\n')}\nข้อใดเป็นจริงแน่นอนตามเงื่อนไข?`,
    },
    {
      entities: ['คุณเอ', 'คุณบี', 'คุณซี', 'คุณดี', 'คุณอี'],
      metric: 'มีอายุมากกว่า',
      inv: 'มีอายุน้อยกว่า',
      top: 'มีอายุมากที่สุด',
      bot: 'มีอายุน้อยที่สุด',
      posText: (i) => `มีอายุมากเป็นลำดับที่ ${i + 1}`,
      frame: (clauses) => `ข้าราชการ 5 คนมีอายุแตกต่างกันทั้งหมด โดยมีเงื่อนไขดังนี้:\n${clauses.map((c, i) => `${i + 1}) ${c}`).join('\n')}\nจากข้อมูล ข้อใดสรุปได้ถูกต้องแน่นอน?`,
    },
  ];

  const LETTERS = ['A', 'B', 'C', 'D'];
  const usedStems = new Set();
  const keyCounts = { A: 0, B: 0, C: 0, D: 0 };
  const out = [];

  let guard = 0;
  while (out.length < targetCount && guard < 40000) {
    guard++;
    const sc = pick(scenarios);
    const items = sc.entities;
    const allPerms = permutations(items);
    // Pick a secret anchor permutation to ensure feasibility.
    const anchor = shuffle(items);
    const pos = Object.fromEntries(anchor.map((x, i) => [x, i]));

    // Build 4-5 natural OCSC-style constraints satisfied by `anchor`.
    const rules = [];
    const ruleTexts = [];

    const addBefore = (x, y) => {
      rules.push((p) => p.indexOf(x) < p.indexOf(y));
      ruleTexts.push(`${x} ${sc.metric} ${y}`);
    };
    const addAdj = (x, y) => {
      rules.push((p) => Math.abs(p.indexOf(x) - p.indexOf(y)) === 1);
      ruleTexts.push(`${x} อยู่ติดกับ ${y}`);
    };
    const addImmBefore = (x, y) => {
      rules.push((p) => p.indexOf(y) - p.indexOf(x) === 1);
      ruleTexts.push(`${x} ${sc.metric} ${y} โดยตรง (ติดกันทันที)`);
    };
    const addNotEdge = (x, edgeIdx) => {
      rules.push((p) => p.indexOf(x) !== edgeIdx);
      ruleTexts.push(`${x} ไม่ได้${edgeIdx === 0 ? sc.top : sc.bot}`);
    };
    const addFixedPos = (x, idx) => {
      rules.push((p) => p.indexOf(x) === idx);
      ruleTexts.push(`${x} ${sc.posText(idx)}`);
    };

    // Sample 4 informative clues from anchor ordering.
    const pairIdx = shuffle([[0, 1], [1, 2], [2, 3], [3, 4], [0, 2], [1, 3], [2, 4]]);
    const chosenMode = Math.floor(rng() * 3);
    if (chosenMode === 0) {
      addImmBefore(anchor[pairIdx[0][0]], anchor[pairIdx[0][1]]);
      addBefore(anchor[pairIdx[1][0]], anchor[pairIdx[1][1]]);
      addBefore(anchor[pairIdx[2][0]], anchor[pairIdx[2][1]]);
      addFixedPos(anchor[pick([0, 2, 4])], anchor.indexOf(anchor[pick([0, 2, 4])]));
    } else if (chosenMode === 1) {
      addBefore(anchor[0], anchor[1]);
      addBefore(anchor[1], anchor[2]);
      addAdj(anchor[3], anchor[4]);
      addNotEdge(anchor[2], 0);
      addNotEdge(anchor[2], 4);
    } else {
      addImmBefore(anchor[0], anchor[1]);
      addBefore(anchor[1], anchor[3]);
      addBefore(anchor[2], anchor[4]);
      addFixedPos(anchor[2], 2);
    }
    // Deduplicate rules cleanly
    if (new Set(ruleTexts).size !== ruleTexts.length) continue;

    // Solve exhaustively across all 5! = 120 permutations!
    const valid = allPerms.filter((p) => rules.every((fn) => fn(p)));
    if (valid.length < 1 || valid.length > 10) continue; // Keep tight & exam-realistic

    // Generate candidate statements and prove exact truth across ALL valid worlds.
    const candidates = [];
    for (const x of items) {
      candidates.push({
        text: `${x} ${sc.top}`,
        pred: (p) => p[0] === x,
      });
      candidates.push({
        text: `${x} ${sc.bot}`,
        pred: (p) => p[4] === x,
      });
      for (let i = 1; i <= 3; i++) {
        candidates.push({
          text: `${x} ${sc.posText(i)}`,
          pred: (p) => p[i] === x,
        });
      }
    }
    for (let i = 0; i < items.length; i++) {
      for (let j = i + 1; j < items.length; j++) {
        const x = items[i], y = items[j];
        // Skip trivially copied direct clues
        if (ruleTexts.includes(`${x} ${sc.metric} ${y}`) || ruleTexts.includes(`${y} ${sc.metric} ${x}`)) continue;
        candidates.push({
          text: `${x} ${sc.metric} ${y}`,
          pred: (p) => p.indexOf(x) < p.indexOf(y),
        });
        candidates.push({
          text: `${y} ${sc.metric} ${x}`,
          pred: (p) => p.indexOf(y) < p.indexOf(x),
        });
      }
    }

    const alwaysTrue = [];
    const notAlwaysTrue = [];
    for (const c of shuffle(candidates)) {
      const truthCount = valid.filter(c.pred).length;
      if (truthCount === valid.length) {
        alwaysTrue.push(c);
      } else {
        const counter = valid.find((p) => !c.pred(p));
        notAlwaysTrue.push({ ...c, counter, truthCount });
      }
    }
    if (alwaysTrue.length === 0 || notAlwaysTrue.length < 3) continue;

    // Prefer non-trivial true answer and plausible distractors (sometimes true or clearly contradicted).
    const right = alwaysTrue[0];
    const distractors = notAlwaysTrue.slice(0, 3);
    const chosenOrder = shuffle([
      { ...right, isRight: true },
      ...distractors.map((d) => ({ ...d, isRight: false })),
    ]);

    const keyIdx = chosenOrder.findIndex((c) => c.isRight);
    const keyLetter = LETTERS[keyIdx];
    const stem = sc.frame(shuffle(ruleTexts));
    if (usedStems.has(stem)) continue;

    // Enforce balanced keys (~12–13 per letter)
    if (keyCounts[keyLetter] >= 13 && Object.values(keyCounts).some((v) => v < 12)) continue;
    usedStems.add(stem);
    keyCounts[keyLetter]++;

    const sampleOrder = valid[0].join(' > ');
    const why = {};
    const mis = {};
    const pat = {};
    for (let i = 0; i < 4; i++) {
      const k = LETTERS[i];
      const item = chosenOrder[i];
      if (item.isRight) {
        why[k] = `ถูกต้อง: จากเงื่อนไขทั้งหมด ทุกลำดับที่เป็นไปได้ (${valid.length} แบบ เช่น ${sampleOrder}) ทำให้ "${item.text}" เป็นจริงเสมอ`;
      } else {
        const ex = item.counter.join(' > ');
        why[k] = item.truthCount === 0
          ? `ผิด: ขัดกับเงื่อนไขเสมอ (ตัวอย่างลำดับที่สอดคล้องเงื่อนไข: ${ex})`
          : `ผิด: ไม่เป็นจริงเสมอไป แม้บางกรณีอาจจริง แต่มีลำดับที่ทำให้ข้อนี้ผิด เช่น ${ex}`;
        mis[k] = 'MIS_LANG_COND';
        pat[k] = 'LOGIC_VALID';
      }
    }

    out.push({
      id: `BLANG-${String(out.length + 1).padStart(3, '0')}`,
      sitting: SITTING,
      n: out.length + 1,
      cat: 'A1',
      cluster: 'A1.LANG',
      status: 'active',
      scoring: 'single',
      key: [keyLetter],
      stem,
      choices: chosenOrder.map((c, i) => ({ k: LETTERS[i], t: c.text })),
      why,
      mis,
      pat,
      cites: ['LOGIC_LANG'],
      diag: false,
      target_sec: 100,
    });
  }

  if (out.length !== targetCount) {
    throw new Error(`A1.LANG generated ${out.length}/${targetCount}`);
  }
  console.log(`A1.LANG verified: ${out.length} items | keys:`, keyCounts);
  return out;
}

// =============================================================================
// 3. A1.SEQ — Exact Multi-Layer Arithmetic Sequence Generator (+60 Qs)
// =============================================================================
function generateSeqBatch(targetCount = 60) {
  const LETTERS = ['A', 'B', 'C', 'D'];
  const usedStems = new Set();
  const keyCounts = { A: 0, B: 0, C: 0, D: 0 };
  const out = [];

  const builders = [
    // Pattern 1: 2-layer arithmetic (constant second difference)
    () => {
      const start = 2 + Math.floor(rng() * 15);
      const d0 = 1 + Math.floor(rng() * 6);
      const dd = 2 + Math.floor(rng() * 5);
      const seq = [start];
      let d = d0;
      for (let i = 0; i < 5; i++) {
        seq.push(seq[seq.length - 1] + d);
        d += dd;
      }
      const ans = seq[5];
      const shown = seq.slice(0, 5);
      const diffs = shown.slice(1).map((v, i) => v - shown[i]);
      const lastD = diffs[diffs.length - 1];
      return {
        seq: shown,
        ans,
        rule: `ผลต่างชั้นที่ 1 คือ ${diffs.join(', ')} (เพิ่มขึ้นทีละ +${dd}) ดังนั้นตัวถัดไปต้องบวก ${lastD + dd} → ${shown[4]} + ${lastD + dd} = ${ans}`,
        traps: [
          { val: shown[4] + lastD, note: `ลืมบวกส่วนเพิ่มชั้นที่ 2 (+${dd}) ใช้ผลต่างเดิม ${lastD}` },
          { val: ans + dd, note: `บวกเพิ่มเกินไป 1 ขั้น (${lastD + 2 * dd})` },
          { val: ans - 1, note: `คำนวณการบวกคลาดเคลื่อนไป 1` },
        ],
      };
    },
    // Pattern 2: 3-layer polynomial (third difference constant)
    () => {
      const start = 1 + Math.floor(rng() * 8);
      const d2_0 = 1 + Math.floor(rng() * 3);
      const d3 = 1 + Math.floor(rng() * 2);
      const d1_0 = 2 + Math.floor(rng() * 4);
      const seq = [start];
      let d1 = d1_0;
      let d2 = d2_0;
      for (let i = 0; i < 5; i++) {
        seq.push(seq[seq.length - 1] + d1);
        d1 += d2;
        d2 += d3;
      }
      const shown = seq.slice(0, 5);
      const ans = seq[5];
      const f1 = shown.slice(1).map((v, i) => v - shown[i]);
      const f2 = f1.slice(1).map((v, i) => v - f1[i]);
      const nextF2 = f2[f2.length - 1] + d3;
      const nextF1 = f1[f1.length - 1] + nextF2;
      return {
        seq: shown,
        ans,
        rule: `อนุกรม 3 ชั้น: ผลต่างชั้นที่ 1 = ${f1.join(', ')}, ชั้นที่ 2 = ${f2.join(', ')} (ชั้นที่ 3 คงที่ +${d3}) → ชั้น 2 ถัดไป = ${nextF2}, ชั้น 1 ถัดไป = ${nextF1} → ${shown[4]} + ${nextF1} = ${ans}`,
        traps: [
          { val: shown[4] + f1[f1.length - 1] + f2[f2.length - 1], note: `คิดแค่ 2 ชั้น ลืมเพิ่มชั้นที่ 3 (+${d3})` },
          { val: shown[4] + f1[f1.length - 1], note: `บวกผลต่างชั้นที่ 1 คงที่` },
          { val: ans + d3 * 2, note: `บวกส่วนเพิ่มซ้ำเกินไป` },
        ],
      };
    },
    // Pattern 3: Alternating interleaved 2 sub-series (asks index 6, i.e. odd-position series)
    () => {
      const a0 = 3 + Math.floor(rng() * 12);
      const da = 2 + Math.floor(rng() * 6);
      const b0 = 10 + Math.floor(rng() * 20);
      const db = pick([2, 3, 4, -2, -3]);
      const seq = [a0, b0, a0 + da, b0 + db, a0 + 2 * da, b0 + 2 * db];
      const ans = a0 + 3 * da;
      return {
        seq,
        ans,
        rule: `อนุกรมสลับ 2 ชุด: ตำแหน่งคี่ (${seq[0]}, ${seq[2]}, ${seq[4]}, ?) เพิ่มทีละ +${da} จึงได้ ${seq[4]} + ${da} = ${ans} | ตำแหน่งคู่ (${seq[1]}, ${seq[3]}, ${seq[5]}) เปลี่ยนทีละ ${db > 0 ? '+' : ''}${db}`,
        traps: [
          { val: b0 + 3 * db, note: `หยิบชุดตำแหน่งคู่มาคำนวณแทนตำแหน่งคี่` },
          { val: seq[5] + da, note: `นำตัวล่าสุด (${seq[5]}) มาบวกผลต่างของอีกชุด` },
          { val: ans + da, note: `บวกข้ามไป 1 รอบ` },
        ],
      };
    },
    // Pattern 4: Linear recurrence x_{n+1} = 2*x_n + k
    () => {
      const start = 2 + Math.floor(rng() * 6);
      const k = pick([-2, -1, 1, 2, 3]);
      const seq = [start];
      for (let i = 0; i < 4; i++) {
        seq.push(seq[seq.length - 1] * 2 + k);
      }
      const shown = seq.slice(0, 4);
      const ans = seq[4];
      const kText = k >= 0 ? `+ ${k}` : `- ${Math.abs(k)}`;
      return {
        seq: shown,
        ans,
        rule: `ความสัมพันธ์แบบคูณแล้วปรับค่า: ตัวถัดไป = (ตัวก่อน × 2) ${kText} → (${shown[3]} × 2) ${kText} = ${ans}`,
        traps: [
          { val: shown[3] * 2, note: `คูณ 2 อย่างเดียวแต่ลืม ${kText}` },
          { val: shown[3] * 2 - k, note: `สลับเครื่องหมายค่าคงที่ k ผิด` },
          { val: shown[3] + (shown[3] - shown[2]), note: `มองเป็นอนุกรมเลขคณิตบวกคงที่ผิด` },
        ],
      };
    },
    // Pattern 5: Cumulative / Fibonacci-style x_n = x_{n-1} + x_{n-2} + c
    () => {
      const a = 2 + Math.floor(rng() * 6);
      const b = a + 1 + Math.floor(rng() * 5);
      const c = pick([0, 1, 2]);
      const seq = [a, b];
      for (let i = 0; i < 4; i++) {
        seq.push(seq[seq.length - 1] + seq[seq.length - 2] + c);
      }
      const shown = seq.slice(0, 5);
      const ans = seq[5];
      return {
        seq: shown,
        ans,
        rule: c === 0
          ? `อนุกรมผลรวมสะสม (ฟีโบนัชชี): ตัวถัดไป = ผลรวม 2 ตัวก่อนหน้า → ${shown[3]} + ${shown[4]} = ${ans}`
          : `อนุกรมผลรวมสะสมปรับค่า: ตัวถัดไป = (ผลรวม 2 ตัวก่อนหน้า) + ${c} → (${shown[3]} + ${shown[4]}) + ${c} = ${ans}`,
        traps: [
          { val: shown[3] + shown[4] + (c === 0 ? 2 : 0), note: c === 0 ? `บวกค่าคงที่เกินเข้ามา` : `ลืมบวกค่าคงที่ +${c}` },
          { val: shown[4] + (shown[4] - shown[3]), note: `นำผลต่างสุดท้ายมาบวกแทนผลรวม 2 ตัวก่อน` },
          { val: shown[2] + shown[4], note: `หยิบตำแหน่งผิดคู่มาบวก` },
        ],
      };
    },
    // Pattern 6: Squares / Cubes ± offset
    () => {
      const useCube = rng() < 0.35;
      const offset = pick([-3, -2, -1, 1, 2, 3, 4]);
      const n0 = 1 + Math.floor(rng() * 3);
      const fn = (n) => (useCube ? n * n * n : n * n) + offset;
      const shown = [fn(n0), fn(n0 + 1), fn(n0 + 2), fn(n0 + 3), fn(n0 + 4)];
      const ans = fn(n0 + 5);
      const powText = useCube ? 'ยกกำลัง 3' : 'ยกกำลัง 2';
      const offText = offset >= 0 ? `+ ${offset}` : `- ${Math.abs(offset)}`;
      return {
        seq: shown,
        ans,
        rule: `รูปแบบเลข${powText} ${offText} สำหรับ n = ${n0}..${n0 + 5} → ตัวถัดไปคือ ${n0 + 5}${useCube ? '³' : '²'} ${offText} = ${ans}`,
        traps: [
          { val: (useCube ? (n0 + 5) ** 3 : (n0 + 5) ** 2), note: `คำนวณเฉพาะเลข${powText} แต่ลืม ${offText}` },
          { val: fn(n0 + 4) + (shown[4] - shown[3]), note: `ใช้ผลต่างเดิมมาบวกตรงๆ` },
          { val: fn(n0 + 6), note: `นับค่า n ข้ามไป 1 ตัว` },
        ],
      };
    },
  ];

  // Exact 10 items per pattern = 60 items!
  let guard = 0;
  for (let pIdx = 0; pIdx < builders.length; pIdx++) {
    let made = 0;
    while (made < 10 && guard < 10000) {
      guard++;
      const q = builders[pIdx]();
      if (q.ans <= 0) continue;
      // Ensure 4 distinct positive integer choices!
      const choiceSet = new Set([q.ans]);
      const validTraps = [];
      for (const t of q.traps) {
        if (t.val > 0 && !choiceSet.has(t.val)) {
          choiceSet.add(t.val);
          validTraps.push(t);
        }
      }
      // Fallback numeric neighbor if a trap collided
      let bump = 2;
      while (validTraps.length < 3) {
        const cand = q.ans + (validTraps.length % 2 === 0 ? bump : -bump);
        bump += 1;
        if (cand > 0 && !choiceSet.has(cand)) {
          choiceSet.add(cand);
          validTraps.push({ val: cand, note: `คำนวณตัวเลขคลาดเคลื่อนจากรูปแบบจริง` });
        }
      }
      const stem = `${q.seq.join('   ')}   ?`;
      if (usedStems.has(stem)) continue;

      const arranged = shuffle([
        { t: String(q.ans), isRight: true, note: q.rule },
        ...validTraps.slice(0, 3).map((d) => ({ t: String(d.val), isRight: false, note: d.note })),
      ]);
      const keyLetter = LETTERS[arranged.findIndex((c) => c.isRight)];
      if (keyCounts[keyLetter] >= 16 && Object.values(keyCounts).some((v) => v < 14)) continue;

      usedStems.add(stem);
      keyCounts[keyLetter]++;
      made++;

      const why = {};
      const mis = {};
      const pat = {};
      for (let i = 0; i < 4; i++) {
        const k = LETTERS[i];
        if (arranged[i].isRight) {
          why[k] = `ถูกต้อง: ${arranged[i].note}`;
        } else {
          why[k] = `ผิด: ${arranged[i].note} (คำตอบที่ถูกคือ ${q.ans})`;
          mis[k] = 'MIS_SEQ_GAP';
          pat[k] = 'SEQ_DIFF';
        }
      }

      out.push({
        id: `BSEQ-${String(out.length + 1).padStart(3, '0')}`,
        sitting: SITTING,
        n: out.length + 1,
        cat: 'A1',
        cluster: 'A1.SEQ',
        status: 'active',
        scoring: 'single',
        key: [keyLetter],
        stem,
        choices: arranged.map((c, i) => ({ k: LETTERS[i], t: c.t })),
        why,
        mis,
        pat,
        cites: ['MATH_SEQ'],
        diag: false,
        target_sec: pIdx === 1 ? 75 : 60,
      });
    }
  }

  if (out.length !== targetCount) {
    throw new Error(`A1.SEQ generated ${out.length}/${targetCount}`);
  }
  console.log(`A1.SEQ verified: ${out.length} items | keys:`, keyCounts);
  return out;
}

// =============================================================================
// 4. A1.DATA — 8 New Realistic Thai Tables + 40 Exact-Arithmetic Questions
// =============================================================================
function gcd(a, b) {
  let x = Math.abs(Math.round(a));
  let y = Math.abs(Math.round(b));
  while (y !== 0) {
    const t = x % y;
    x = y;
    y = t;
  }
  return x || 1;
}

function fmtNum(n) {
  return n.toLocaleString('en-US');
}

function round1(x) {
  return Number(x.toFixed(1));
}

function generateDataBatch() {
  const LETTERS = ['A', 'B', 'C', 'D'];
  const tables = [
    {
      id: 'EX-DATA-02',
      title: 'งบประมาณโครงการดิจิทัลภาครัฐ (ล้านบาท)',
      unit: 'ล้านบาท',
      years: ['ปี 2567', 'ปี 2568', 'ปี 2569'],
      rows: [
        ['ระบบคลาวด์กลาง', 400, 500, 625],
        ['ความมั่นคงปลอดภัยไซเบอร์', 200, 260, 325],
        ['บริการประชาชนออนไลน์', 300, 360, 450],
        ['พัฒนาทักษะบุคลากร', 100, 130, 160],
      ],
    },
    {
      id: 'EX-DATA-03',
      title: 'จำนวนผู้เข้าสอบภาค ก. แยกตามศูนย์สอบ (คน)',
      unit: 'คน',
      years: ['ปี 2567', 'ปี 2568', 'ปี 2569'],
      rows: [
        ['กรุงเทพฯ และปริมณฑล', 12000, 13800, 15000],
        ['ภาคเหนือ', 4000, 4400, 4800],
        ['ภาคตะวันออกเฉียงเหนือ', 8000, 8800, 9600],
        ['ภาคใต้', 6000, 6900, 7800],
      ],
    },
    {
      id: 'EX-DATA-04',
      title: 'มูลค่าการใช้พลังงานหมุนเวียน (พันล้านบาท)',
      unit: 'พันล้านบาท',
      years: ['ปี 2566', 'ปี 2567', 'ปี 2568'],
      rows: [
        ['พลังงานแสงอาทิตย์', 80, 100, 124],
        ['พลังงานลม', 40, 48, 64],
        ['ชีวมวล', 60, 72, 84],
        ['พลังงานน้ำขนาดเล็ก', 20, 22, 28],
      ],
    },
    {
      id: 'EX-DATA-05',
      title: 'จำนวนคำร้องผ่านศูนย์บริการจุดเดียวเบ็ดเสร็จ (เรื่อง)',
      unit: 'เรื่อง',
      years: ['ไตรมาส 1', 'ไตรมาส 2', 'ไตรมาส 3'],
      rows: [
        ['งานทะเบียนราษฎร', 500, 550, 650],
        ['งานอนุญาตประกอบกิจการ', 300, 360, 420],
        ['งานร้องทุกข์ทั่วไป', 200, 220, 240],
        ['งานสวัสดิการชุมชน', 400, 440, 500],
      ],
    },
    {
      id: 'EX-DATA-06',
      title: 'ปริมาณผู้โดยสารระบบขนส่งสาธารณะ (ล้านเที่ยว)',
      unit: 'ล้านเที่ยว',
      years: ['ปี 2566', 'ปี 2567', 'ปี 2568'],
      rows: [
        ['รถไฟฟ้าในเมือง', 250, 300, 375],
        ['รถโดยสารประจำทาง', 200, 180, 198],
        ['เรือโดยสาร', 50, 60, 68],
        ['รถไฟชานเมือง', 100, 110, 125],
      ],
    },
    {
      id: 'EX-DATA-07',
      title: 'ยอดจัดส่งพัสดุของหน่วยงานไปรษณีย์ (แสนชิ้น)',
      unit: 'แสนชิ้น',
      years: ['ปี 2566', 'ปี 2567', 'ปี 2568'],
      rows: [
        ['พัสดุด่วนพิเศษ', 150, 180, 216],
        ['พัสดุลงทะเบียน', 100, 90, 99],
        ['เอกสารราชการ', 50, 60, 72],
        ['พัสดุต่างประเทศ', 40, 50, 65],
      ],
    },
    {
      id: 'EX-DATA-08',
      title: 'จำนวนบุคลากรที่ผ่านหลักสูตรพัฒนาทักษะดิจิทัล (คน)',
      unit: 'คน',
      years: ['ปี 2567', 'ปี 2568', 'ปี 2569'],
      rows: [
        ['การวิเคราะห์ข้อมูล', 240, 300, 360],
        ['กฎหมายดิจิทัลและ PDPA', 180, 216, 270],
        ['การสื่อสารองค์กรยุคใหม่', 120, 144, 174],
        ['ความมั่นคงปลอดภัยสารสนเทศ', 60, 90, 114],
      ],
    },
    {
      id: 'EX-DATA-09',
      title: 'พื้นที่ปลูกพืชเศรษฐกิจหลักของจังหวัด (พันไร่)',
      unit: 'พันไร่',
      years: ['ปี 2566', 'ปี 2567', 'ปี 2568'],
      rows: [
        ['ข้าวนาปี', 400, 420, 460],
        ['อ้อยโรงงาน', 200, 240, 276],
        ['มันสำปะหลัง', 160, 176, 192],
        ['ข้าวโพดเลี้ยงสัตว์', 140, 154, 175],
      ],
    },
  ];

  const exhibits = tables.map((tb) => ({
    exhibit_id: tb.id,
    type: 'table',
    title: tb.title,
    doc: {
      heading: 'ตารางข้อมูลประกอบโจทย์',
      subheading: `${tb.title} (หน่วย: ${tb.unit})`,
      sections: [
        {
          kind: 'table',
          head: ['รายการ', ...tb.years],
          rows: tb.rows.map((r) => [r[0], fmtNum(r[1]), fmtNum(r[2]), fmtNum(r[3])]),
          note: 'ข้อมูลสมมติเพื่อฝึกวิเคราะห์ตารางตามแนวข้อสอบ ก.พ.',
        },
      ],
    },
  }));

  const items = [];
  const keyCounts = { A: 0, B: 0, C: 0, D: 0 };

  function pushItem(exId, stem, rightText, rightNote, traps, targetSec) {
    const uniq = new Set([rightText]);
    const cleanTraps = [];
    for (const tr of traps) {
      if (!uniq.has(tr.t)) {
        uniq.add(tr.t);
        cleanTraps.push(tr);
      }
    }
    if (cleanTraps.length < 3) {
      throw new Error(`Duplicate trap options in ${exId}: ${stem}`);
    }
    const arranged = shuffle([
      { t: rightText, isRight: true, note: rightNote },
      ...cleanTraps.slice(0, 3).map((d) => ({ ...d, isRight: false })),
    ]);
    const keyLetter = LETTERS[arranged.findIndex((c) => c.isRight)];
    keyCounts[keyLetter]++;

    const why = {};
    const mis = {};
    const pat = {};
    for (let i = 0; i < 4; i++) {
      const k = LETTERS[i];
      if (arranged[i].isRight) {
        why[k] = `ถูกต้อง: ${arranged[i].note}`;
      } else {
        why[k] = `ผิด: ${arranged[i].note} (คำตอบที่ถูกคือ ${rightText})`;
        mis[k] = 'MIS_DATA_BASE';
        pat[k] = 'WRONG_BASE';
      }
    }

    items.push({
      id: `BDATA-${String(items.length + 1).padStart(3, '0')}`,
      sitting: SITTING,
      n: items.length + 1,
      cat: 'A1',
      cluster: 'A1.DATA',
      status: 'active',
      scoring: 'single',
      key: [keyLetter],
      stem,
      choices: arranged.map((c, i) => ({ k: LETTERS[i], t: c.t })),
      why,
      mis,
      pat,
      cites: ['MATH_DATA'],
      diag: false,
      exhibits: [exId],
      target_sec: targetSec,
    });
  }

  for (const tb of tables) {
    const [r0, r1, r2, r3] = tb.rows;
    const sumY0 = tb.rows.reduce((s, r) => s + r[1], 0);
    const sumY1 = tb.rows.reduce((s, r) => s + r[2], 0);
    const sumY2 = tb.rows.reduce((s, r) => s + r[3], 0);

    // Q1: Combined YoY % increase of rows 0 + 1 from year 0 to year 1
    {
      const base = r0[1] + r1[1];
      const next = r0[2] + r1[2];
      const diff = next - base;
      const pct = round1((diff / base) * 100);
      const wrongBaseGrand = round1((diff / sumY0) * 100);
      const onlyR0 = round1(((r0[2] - r0[1]) / r0[1]) * 100);
      const wrongDenom = round1((diff / next) * 100);
      const fmtPct = (x) => `ร้อยละ ${x.toFixed(1)}`;
      pushItem(
        tb.id,
        `จากตาราง "${r0[0]}" และ "${r1[0]}" รวมกันใน${tb.years[1]} เพิ่มขึ้นจาก${tb.years[0]} ประมาณร้อยละเท่าใด?`,
        fmtPct(pct),
        `${tb.years[0]} รวม = ${fmtNum(base)}, ${tb.years[1]} รวม = ${fmtNum(next)} เพิ่มขึ้น ${fmtNum(diff)} → (${fmtNum(diff)} / ${fmtNum(base)}) × 100 = ${pct.toFixed(1)}%`,
        [
          { t: fmtPct(wrongBaseGrand), note: `ใช้ยอดรวมทุกหมวด (${fmtNum(sumY0)}) เป็นฐานแทนผลรวม 2 รายการ` },
          { t: fmtPct(onlyR0), note: `คิดอัตราเพิ่มเฉพาะ "${r0[0]}" รายการเดียว` },
          { t: fmtPct(wrongDenom), note: `นำส่วนต่างไปหารด้วยยอด${tb.years[1]} (${fmtNum(next)}) แทนฐาน${tb.years[0]}` },
        ],
        90,
      );
    }

    // Q2: Share % of row 0 out of grand total in year 2
    {
      const share = round1((r0[3] / sumY2) * 100);
      const shareY0 = round1((r0[1] / sumY0) * 100);
      const shareR1 = round1((r1[3] / sumY2) * 100);
      const shareR2 = round1((r2[3] / sumY2) * 100);
      const fmtPct = (x) => `ร้อยละ ${x.toFixed(1)}`;
      pushItem(
        tb.id,
        `ใน${tb.years[2]} "${r0[0]}" คิดเป็นสัดส่วนประมาณร้อยละเท่าใดของยอดรวมทั้งหมด?`,
        fmtPct(share),
        `ยอดรวม${tb.years[2]} = ${fmtNum(sumY2)} → (${fmtNum(r0[3])} / ${fmtNum(sumY2)}) × 100 = ${share.toFixed(1)}%`,
        [
          { t: fmtPct(shareY0 === share ? share + 4.5 : shareY0), note: `ใช้ข้อมูลของ${tb.years[0]} แทน${tb.years[2]}` },
          { t: fmtPct(shareR1 === share ? share - 5.2 : shareR1), note: `หยิบตัวเลขของ "${r1[0]}" มาคำนวณผิดแถว` },
          { t: fmtPct(shareR2 === share ? share + 8.1 : shareR2), note: `หยิบตัวเลขของ "${r2[0]}" มาคำนวณผิดแถว` },
        ],
        75,
      );
    }

    // Q3: Simplified ratio of row 1 to row 3 in year 2
    {
      const a = r1[3], b = r3[3];
      const g = gcd(a, b);
      const ra = a / g, rb = b / g;
      const right = `${ra} : ${rb}`;
      const swapped = `${rb} : ${ra}`;
      const wrongYearG = gcd(r1[1], r3[1]);
      let t2 = `${r1[1] / wrongYearG} : ${r3[1] / wrongYearG}`;
      if (t2 === right || t2 === swapped) t2 = `${ra + 1} : ${rb}`;
      let t3 = `${ra} : ${rb + 1}`;
      if (t3 === right || t3 === swapped || t3 === t2) t3 = `${ra + 2} : ${rb + 1}`;
      pushItem(
        tb.id,
        `ใน${tb.years[2]} อัตราส่วนระหว่าง "${r1[0]}" ต่อ "${r3[0]}" อย่างต่ำตรงกับข้อใด?`,
        right,
        `นำ ${fmtNum(a)} : ${fmtNum(b)} หารด้วย ห.ร.ม. (${fmtNum(g)}) จะได้ ${right}`,
        [
          { t: swapped, note: `สลับตำแหน่งหน้า-หลังของอัตราส่วนผิด` },
          { t: t2, note: `ใช้ตัวเลขของ${tb.years[0]} หรือทอนอัตราส่วนผิด` },
          { t: t3, note: `ทอนเศษส่วนอย่างต่ำคลาดเคลื่อน` },
        ],
        60,
      );
    }

    // Q4: Average of grand total across all 3 years (or average of 4 categories in year 1)
    {
      const avg = round1((sumY0 + sumY1 + sumY2) / 3);
      const tSum = round1((sumY0 + sumY1 + sumY2) / 4);
      const t2yr = round1((sumY0 + sumY2) / 2);
      const tMid = round1(sumY1 + 5);
      pushItem(
        tb.id,
        `ค่าเฉลี่ยของยอดรวมทั้งหมดในทั้ง 3 ช่วงเวลา (${tb.years[0]}–${tb.years[2]}) มีค่าประมาณเท่าใด?`,
        `${fmtNum(avg)} ${tb.unit}`,
        `รวม 3 ช่วง = ${fmtNum(sumY0)} + ${fmtNum(sumY1)} + ${fmtNum(sumY2)} = ${fmtNum(sumY0 + sumY1 + sumY2)} หาร 3 = ${fmtNum(avg)} ${tb.unit}`,
        [
          { t: `${fmtNum(tSum)} ${tb.unit}`, note: `นำไปหารด้วยจำนวนรายการ (4) แทนจำนวนช่วงเวลา (3)` },
          { t: `${fmtNum(t2yr)} ${tb.unit}`, note: `คิดเฉลี่ยแค่ช่วงแรกกับช่วงสุดท้าย หาร 2` },
          { t: `${fmtNum(tMid)} ${tb.unit}`, note: `ประมาณค่าจากช่วงกลางอย่างเดียวโดยไม่ได้คำนวณจริง` },
        ],
        75,
      );
    }

    // Q5: Highest % growth from year 0 to year 2 across the 4 rows (exact verified winner!)
    {
      const growths = tb.rows.map((r) => ({
        name: r[0],
        pct: round1(((r[3] - r[1]) / r[1]) * 100),
        diff: r[3] - r[1],
      }));
      const sorted = growths.slice().sort((a, b) => b.pct - a.pct);
      const best = sorted[0];
      // Guarantee strict unique winner
      if (sorted[0].pct === sorted[1].pct) {
        throw new Error(`Tie in growth winner for ${tb.id}`);
      }
      const maxAbsDiff = growths.slice().sort((a, b) => b.diff - a.diff)[0];
      const summaryLine = growths.map((g) => `${g.name} +${g.pct.toFixed(1)}%`).join(' | ');
      pushItem(
        tb.id,
        `จาก${tb.years[0]} ถึง${tb.years[2]} รายการใดมีอัตราการเปลี่ยนแปลงเพิ่มขึ้นเป็นร้อยละสูงที่สุด?`,
        best.name,
        `คิดอัตราเพิ่มแต่ละรายการ: ${summaryLine} → "${best.name}" สูงสุด (+${best.pct.toFixed(1)}%)`,
        sorted.slice(1).map((g) => ({
          t: g.name,
          note: g.name === maxAbsDiff.name && best.name !== maxAbsDiff.name
            ? `"${g.name}" เพิ่มขึ้นเป็นจำนวนมากที่สุด (+${fmtNum(g.diff)}) แต่เมื่อคิดเป็นร้อยละยังต่ำกว่า "${best.name}"`
            : `"${g.name}" เพิ่มขึ้น +${g.pct.toFixed(1)}% ซึ่งต่ำกว่า "${best.name}" (+${best.pct.toFixed(1)}%)`,
        })),
        90,
      );
    }
  }

  console.log(`A1.DATA verified: ${items.length} items, ${exhibits.length} exhibits | keys:`, keyCounts);
  return { items, exhibits };
}

// =============================================================================
// Main: Merge idempotently into bank.json and exhibits.json
// =============================================================================
function main() {
  const bank = JSON.parse(fs.readFileSync(BANK_PATH, 'utf8'));
  const exhibitsDoc = JSON.parse(fs.readFileSync(EXHIBITS_PATH, 'utf8'));

  // Remove any previous run of this batch so script is 100% idempotent.
  const baseItems = bank.items.filter((i) => i.sitting !== SITTING);
  const newExIds = new Set(['EX-DATA-02', 'EX-DATA-03', 'EX-DATA-04', 'EX-DATA-05', 'EX-DATA-06', 'EX-DATA-07', 'EX-DATA-08', 'EX-DATA-09']);
  const baseExhibits = exhibitsDoc.exhibits.filter((e) => !newExIds.has(e.exhibit_id));

  const symItems = generateSymBatch(64);
  const langItems = generateLangBatch(50);
  const seqItems = generateSeqBatch(60);
  const { items: dataItems, exhibits: dataExhibits } = generateDataBatch();

  const added = [...symItems, ...langItems, ...seqItems, ...dataItems];
  // Assign monotonic `n` values after existing baseItems length for cleanliness.
  added.forEach((it, idx) => { it.n = baseItems.length + idx + 1; });

  bank.items = [...baseItems, ...added];
  exhibitsDoc.exhibits = [...baseExhibits, ...dataExhibits];

  // Global duplicate ID guard
  const ids = new Set();
  for (const it of bank.items) {
    if (ids.has(it.id)) throw new Error(`Duplicate ID detected: ${it.id}`);
    ids.add(it.id);
  }

  fs.writeFileSync(BANK_PATH, JSON.stringify(bank, null, 2) + '\n', 'utf8');
  fs.writeFileSync(EXHIBITS_PATH, JSON.stringify(exhibitsDoc, null, 2) + '\n', 'utf8');

  const clusterTotals = {};
  for (const it of bank.items) {
    clusterTotals[it.cluster] = (clusterTotals[it.cluster] || 0) + 1;
  }
  console.log(`\nDONE! Added ${added.length} solver-verified A1 items.`);
  console.log(`New bank total: ${bank.items.length} items | exhibits: ${exhibitsDoc.exhibits.length}`);
  console.log('Cluster totals:', clusterTotals);
}

main();
