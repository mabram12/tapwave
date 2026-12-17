"use strict";
// Tapwave for the web. Songs are composed from each level's seed and synthesized live with Web Audio.
const store = { get: (k, d) => { try { const v = localStorage.getItem("tapwave." + k); return v == null ? d : JSON.parse(v); } catch { return d; } },
  set: (k, v) => { try { localStorage.setItem("tapwave." + k, JSON.stringify(v)); } catch {} } };
const SCALES = { major: [0, 2, 4, 5, 7, 9, 11], minor: [0, 2, 3, 5, 7, 8, 10], dorian: [0, 2, 3, 5, 7, 9, 10], lydian: [0, 2, 4, 6, 7, 9, 11], phrygian: [0, 1, 3, 5, 7, 8, 10], mixolydian: [0, 2, 4, 5, 7, 9, 10] };
const LEVELS = [
  { id: 0, name: "First Pulse", mood: "Warm-up", bpm: 88, seed: 11, bars: 22, density: 0.15, chord: 0, scale: "major", root: 60 },
  { id: 1, name: "Night Drive", mood: "Chill synth", bpm: 96, seed: 2024, bars: 26, density: 0.3, chord: 0.2, scale: "dorian", root: 57 },
  { id: 2, name: "Paper Lanterns", mood: "Floaty", bpm: 104, seed: 777, bars: 26, density: 0.4, chord: 0.3, scale: "lydian", root: 62 },
  { id: 3, name: "Static Bloom", mood: "Glitchy", bpm: 112, seed: 4242, bars: 28, density: 0.5, chord: 0.4, scale: "minor", root: 58 },
  { id: 4, name: "Glass Circuit", mood: "Bright", bpm: 120, seed: 9001, bars: 28, density: 0.6, chord: 0.5, scale: "mixolydian", root: 60 },
  { id: 5, name: "Overclock", mood: "Driving", bpm: 128, seed: 31337, bars: 30, density: 0.7, chord: 0.6, scale: "phrygian", root: 56 },
  { id: 6, name: "Solar Flare", mood: "Intense", bpm: 138, seed: 65535, bars: 34, density: 0.82, chord: 0.7, scale: "minor", root: 61 },
  { id: 7, name: "Event Horizon", mood: "Final", bpm: 150, seed: 123456789, bars: 38, density: 0.92, chord: 0.85, scale: "dorian", root: 55 },
];
const difficulty = (l) => Math.min(5, Math.max(1, Math.round(l.density * 4 + (l.bpm - 85) / 25)));
const SKINS = [
  { id: "neon", name: "Neon", top: "#0B0820", bot: "#1E0B3A", lanes: ["#FF3D9A", "#3DE1FF", "#8CFF5A", "#FFD23D"], accent: "#B57BFF", shape: "pill" },
  { id: "mint", name: "Mint", stars: 6, top: "#05201C", bot: "#0C3B33", lanes: ["#7CFFCB", "#4FE3B0", "#A8FFE0", "#2EC4A0"], accent: "#E6FFF6", shape: "circle" },
  { id: "ember", name: "Ember", stars: 14, top: "#1A0500", bot: "#3D0F00", lanes: ["#FF6A00", "#FF9E2C", "#FFC857", "#FF3B1F"], accent: "#FFE0B0", shape: "diamond" },
  { id: "sunset", name: "Sunset", top: "#2B0F4C", bot: "#F25F5C", lanes: ["#FFE066", "#F25F5C", "#70C1B3", "#247BA0"], accent: "#FFE066", shape: "pill" },
  { id: "glacier", name: "Glacier", top: "#0A1A2F", bot: "#2D6A8F", lanes: ["#E0F7FF", "#9ADCFF", "#5BC0EB", "#C3B1FF"], accent: "#FFFFFF", shape: "diamond" },
  { id: "arcade", name: "Arcade", top: "#000000", bot: "#101030", lanes: ["#FF0040", "#00FF66", "#00B3FF", "#FFEE00"], accent: "#FFFFFF", shape: "square" },
  { id: "aurora", name: "Aurora", top: "#020812", bot: "#0B3D2E", lanes: ["#6CFFB8", "#5AB6FF", "#C77DFF", "#3DFFE8"], accent: "#D6FFF0", shape: "circle" },
];
let prog = store.get("progress", { best: {}, stars: {}, grades: {} }), skinId = store.get("skin", "neon"), offsetMs = store.get("offset", 0);
const totalStars = () => Object.entries(prog.stars).filter(([k]) => +k < 1000).reduce((a, [, v]) => a + v, 0);
const skinUnlocked = (s) => !s.stars || totalStars() >= s.stars;

function rng(seed) {
  let a = seed >>> 0;
  const next = () => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  return { next, chance: (p) => next() < p, pick: (arr) => arr[Math.floor(next() * arr.length)], int: (lo, hi) => lo + Math.floor(next() * (hi - lo + 1)) };
}
function dailyLevel(d = new Date()) {
  const key = d.getFullYear() * 10000 + (d.getMonth() + 1) * 100 + d.getDate(), R = rng(key);
  const names = ["Neon", "Velvet", "Chrome", "Prism", "Echo", "Lunar", "Pixel", "Tidal", "Hyper", "Cinder"], nouns = ["Rush", "Drift", "Cascade", "Spark", "Run", "Haze", "Loop", "Bloom", "Surge", "Waltz"];
  return { id: 1000 + (key % 100000), name: `${R.pick(names)} ${R.pick(nouns)}`, mood: "Daily Remix", bpm: R.int(100, 140), seed: (key * 2654435761) >>> 0, bars: 30,
    density: 0.45 + R.next() * 0.35, chord: 0.5, scale: R.pick(Object.keys(SCALES)), root: R.int(55, 63), daily: true };
}

// ---------- composer (same structure as SongGenerator.swift) ----------
const PROGS = [[0, 5, 3, 4], [0, 3, 4, 4], [5, 3, 0, 4], [0, 4, 5, 3], [0, 6, 5, 4], [0, 2, 3, 4], [3, 4, 0, 0], [0, 5, 1, 4]];
function makeMotif(density, R) {
  let steps = [], lastStep = -8; const minGap = density > 0.75 ? 1 : 2;
  for (let s = 0; s < 32; s++) {
    const p = s % 8 === 0 ? 0.95 : s % 4 === 0 ? 0.55 + density * 0.4 : s % 2 === 0 ? density * 0.6 : density > 0.75 ? (density - 0.75) * 1.6 : 0;
    if (s - lastStep >= minGap && R.chance(p)) { steps.push(s); lastStep = s; }
  }
  if (!steps.length) steps = [0, 8, 16, 24];
  let off = R.pick([0, 2, 4]); const out = [];
  steps.forEach((s, i) => {
    const next = i + 1 < steps.length ? steps[i + 1] : 32;
    if (i > 0) { off += R.pick([-2, -1, -1, 1, 1, 2, 3, -3, 0]); off = Math.min(6, Math.max(-2, off)); }
    if (s % 8 === 0) off = [0, 2, 4].reduce((a, b) => (Math.abs(b - off) < Math.abs(a - off) ? b : a));
    out.push({ step: s, len: Math.min(4, next - s), off });
  });
  return out;
}
function compose(L) {
  const R = rng(L.seed), scale = SCALES[L.scale], beat = 60 / L.bpm, step = beat / 4, bar = beat * 4, intro = 2, outro = 2, total = L.bars;
  const midi = (deg, oct) => { const n = scale.length, d = ((deg % n) + n) % n, o = Math.floor(deg / n); return L.root + 12 * (oct + o) + scale[d]; };
  const prog = R.pick(PROGS), mA = makeMotif(L.density, R), mB = makeMotif(Math.min(1, L.density + 0.15), R);
  const ev = [], notes = [], t = (b, s) => b * bar + s * step;
  const E = (time, dur, ins, m, v = 1) => ev.push({ time, dur, ins, m, v });
  for (let b = 0; b < total; b++) {
    const chord = prog[b % prog.length], isIntro = b < intro, isOutro = b >= total - outro, body = b - intro;
    const secB = !isIntro && !isOutro && Math.floor(body / 8) % 2 === 1, lastOfSec = !isIntro && body % 8 === 7;
    for (const tone of [0, 2, 4]) E(t(b, 0), bar, "pad", midi(chord + tone, 0));
    if (isOutro) {
      if (b === total - outro) { E(t(b, 0), 0.4, "kick"); E(t(b, 0), bar * 2, "chime", midi(0, 1)); E(t(b, 0), bar, "bass", midi(0, -2)); notes.push({ time: t(b, 0), lane: 1 }, { time: t(b, 0), lane: 2 }); }
      continue;
    }
    for (let s = 0; s < 16; s++) {
      if (isIntro) { if (s % 4 === 2) E(t(b, s), 0.05, "hat", 0, 0.8); continue; }
      if (secB) s === 14 ? E(t(b, s), 0.25, "ohat", 0, 0.8) : E(t(b, s), 0.05, "hat", 0, s % 2 === 0 ? 0.9 : 0.5);
      else if (s % 2 === 0) E(t(b, s), 0.05, "hat", 0, s % 4 === 0 ? 0.9 : 0.6);
    }
    if (isIntro) { if (b === intro - 1) for (let k = 0; k < 4; k++) E(t(b, k * 4), 0.5, "chime", midi(k === 3 ? 4 : 0, 2), 0.35); continue; }
    const kicks = secB ? [0, 4, 8, 12] : [0, 8];
    if (!secB) { if (R.chance(0.5)) kicks.push(10); if (R.chance(0.3)) kicks.push(6); }
    for (const s of kicks.sort((a, c) => a - c)) { E(t(b, s), 0.35, "kick"); E(t(b, s), step * 2, "bass", midi(chord, -2)); }
    if (secB) for (const s of [2, 6, 10, 14]) E(t(b, s), step * 1.5, "bass", midi(chord, -1), 0.7);
    for (const s of lastOfSec ? [4, 12, 13, 14, 15] : [4, 12]) E(t(b, s), 0.2, "snare", 0, s > 12 ? 0.65 : 1);
    const motif = secB ? mB : mA, half = b % 2, offs = motif.map((n) => n.off), lo = Math.min(...offs), hi = Math.max(...offs);
    for (const n of motif) {
      if (Math.floor(n.step / 16) !== half) continue;
      const s = n.step % 16, time = t(b, s);
      E(time, n.len * step * 0.9, "lead", midi(chord + n.off, 1), s % 4 === 0 ? 1 : 0.8);
      const lane = Math.min(3, Math.max(0, Math.floor((n.off - lo) * 4 / Math.max(1, hi - lo + 1))));
      notes.push({ time, lane });
      if (s === 0 && secB && R.chance(L.chord)) { notes.push({ time, lane: (lane + 2) % 4 }); E(time, bar, "chime", midi(chord + 4, 2), 0.5); }
    }
  }
  notes.sort((a, c) => (a.time === c.time ? a.lane - c.lane : a.time - c.time));
  ev.sort((a, c) => a.time - c.time);
  return { events: ev, notes: notes.map((n, i) => ({ ...n, id: i, state: 0 })), duration: total * bar + 2.5, beat };
}

// ---------- synth ----------
let AC = null, master, noiseBuf;
function audio() {
  if (AC) return AC;
  AC = new (window.AudioContext || window.webkitAudioContext)();
  master = AC.createGain(); master.gain.value = 0.55;
  const comp = AC.createDynamicsCompressor(); master.connect(comp); comp.connect(AC.destination);
  noiseBuf = AC.createBuffer(1, AC.sampleRate, AC.sampleRate); const d = noiseBuf.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
  return AC;
}
const hz = (m) => 440 * Math.pow(2, (m - 69) / 12);
function env(g, t, a, peak, decayTo, dur) { g.gain.setValueAtTime(0.0001, t); g.gain.linearRampToValueAtTime(peak, t + a); g.gain.exponentialRampToValueAtTime(Math.max(0.0001, decayTo), t + dur); }
function play(e, t) {
  const v = e.v;
  if (e.ins === "kick") {
    const o = AC.createOscillator(), g = AC.createGain(); o.frequency.setValueAtTime(150, t); o.frequency.exponentialRampToValueAtTime(42, t + 0.12);
    env(g, t, 0.002, 0.9 * v, 0.001, 0.35); o.connect(g).connect(master); o.start(t); o.stop(t + 0.4);
  } else if (e.ins === "snare" || e.ins === "hat" || e.ins === "ohat") {
    const n = AC.createBufferSource(); n.buffer = noiseBuf; const f = AC.createBiquadFilter(), g = AC.createGain();
    if (e.ins === "snare") { f.type = "bandpass"; f.frequency.value = 1800; env(g, t, 0.001, 0.45 * v, 0.001, 0.2);
      const o = AC.createOscillator(), og = AC.createGain(); o.frequency.value = 185; env(og, t, 0.001, 0.25 * v, 0.001, 0.12); o.connect(og).connect(master); o.start(t); o.stop(t + 0.15); }
    else { f.type = "highpass"; f.frequency.value = 7000; env(g, t, 0.001, 0.16 * v, 0.001, e.ins === "ohat" ? 0.25 : 0.05); }
    n.connect(f).connect(g).connect(master); n.start(t, Math.random() * 0.5); n.stop(t + e.dur + 0.05);
  } else if (e.ins === "bass") {
    const o = AC.createOscillator(), s = AC.createOscillator(), f = AC.createBiquadFilter(), g = AC.createGain();
    o.type = "sawtooth"; o.frequency.value = hz(e.m); s.frequency.value = hz(e.m); f.type = "lowpass"; f.frequency.setValueAtTime(900, t); f.frequency.exponentialRampToValueAtTime(220, t + e.dur);
    env(g, t, 0.005, 0.32 * v, 0.02, e.dur); o.connect(f); s.connect(f); f.connect(g).connect(master); o.start(t); s.start(t); o.stop(t + e.dur + 0.05); s.stop(t + e.dur + 0.05);
  } else if (e.ins === "lead") {
    const o = AC.createOscillator(), o2 = AC.createOscillator(), f = AC.createBiquadFilter(), g = AC.createGain();
    o.type = "square"; o2.type = "triangle"; o.frequency.value = o2.frequency.value = hz(e.m); f.type = "lowpass"; f.frequency.value = 2600;
    env(g, t, 0.01, 0.13 * v, 0.01, Math.max(0.12, e.dur)); o.connect(f); o2.connect(f); f.connect(g).connect(master);
    o.start(t); o2.start(t); o.stop(t + e.dur + 0.1); o2.stop(t + e.dur + 0.1);
  } else if (e.ins === "pad") {
    const g = AC.createGain(), f = AC.createBiquadFilter(); f.type = "lowpass"; f.frequency.value = 1200;
    g.gain.setValueAtTime(0.0001, t); g.gain.linearRampToValueAtTime(0.035, t + 0.4); g.gain.linearRampToValueAtTime(0.0001, t + e.dur);
    for (const det of [-7, 7]) { const o = AC.createOscillator(); o.type = "sawtooth"; o.frequency.value = hz(e.m); o.detune.value = det; o.connect(f); o.start(t); o.stop(t + e.dur + 0.05); }
    f.connect(g).connect(master);
  } else if (e.ins === "chime") {
    for (const [mul, amp] of [[1, 1], [2.01, 0.35], [3.98, 0.12]]) {
      const o = AC.createOscillator(), g = AC.createGain(); o.frequency.value = hz(e.m) * mul; env(g, t, 0.003, 0.12 * v * amp, 0.0005, Math.min(e.dur, 2));
      o.connect(g).connect(master); o.start(t); o.stop(t + Math.min(e.dur, 2) + 0.05);
    }
  }
}

// ---------- gameplay ----------
const PERFECT = 0.045, GREAT = 0.09, GOOD = 0.14, APPROACH = 1.4, POINTS = { perfect: 300, great: 200, good: 100, miss: 0 };
const cv = document.getElementById("cv"), ctx = cv.getContext("2d");
let G = null;
function start(L) {
  audio(); AC.resume();
  const song = compose(L);
  G = { L, song, t0: AC.currentTime + 0.6, nextEv: 0, score: 0, combo: 0, maxCombo: 0, counts: { perfect: 0, great: 0, good: 0, miss: 0 }, health: 100, fx: [], press: [0, 0, 0, 0], done: false, judge: null };
  document.getElementById("menu").style.display = "none"; cv.style.display = "block"; resize();
  requestAnimationFrame(tick);
}
const now = () => AC.currentTime - G.t0 - offsetMs / 1000;
function resize() { const d = window.devicePixelRatio || 1; cv.width = innerWidth * d; cv.height = innerHeight * d; ctx.setTransform(d, 0, 0, d, 0, 0); }
window.addEventListener("resize", () => G && resize());
function judge(n, j) {
  n.state = j === "miss" ? 2 : 1; G.counts[j]++;
  if (j === "miss") { G.combo = 0; G.health = Math.max(0, G.health - 9); navigator.vibrate && navigator.vibrate(25); }
  else { G.combo++; G.maxCombo = Math.max(G.maxCombo, G.combo); G.score += POINTS[j] * (1 + Math.min(3, Math.floor(G.combo / 10))); G.health = Math.min(100, G.health + (j === "perfect" ? 3 : 2)); G.fx.push({ lane: n.lane, age: 0, j }); }
  G.judge = { j, age: 0 };
  if (G.health <= 0) finish(true);
}
function tap(lane) {
  if (!G || G.done) return;
  G.press[lane] = 0.12;
  const t = now(); let best = null, bd = 9;
  for (const n of G.song.notes) { if (n.state || n.lane !== lane) continue; const d = Math.abs(n.time - t); if (d < bd) { bd = d; best = n; } if (n.time - t > GOOD) break; }
  if (!best || bd > GOOD) return;
  judge(best, bd <= PERFECT ? "perfect" : bd <= GREAT ? "great" : "good");
}
cv.addEventListener("pointerdown", (e) => { e.preventDefault(); tap(Math.min(3, Math.max(0, Math.floor(e.clientX / (innerWidth / 4))))); });
window.addEventListener("keydown", (e) => { const k = "dfjk".indexOf(e.key.toLowerCase()); if (k >= 0) tap(k); });
function finish(failed) {
  if (G.done) return; G.done = true;
  if (failed) { for (const n of G.song.notes) if (!n.state) { n.state = 2; G.counts.miss++; } master.gain.setTargetAtTime(0, AC.currentTime, 0.1); }
  const c = G.counts, total = c.perfect + c.great + c.good + c.miss, acc = total ? (c.perfect + c.great * 0.7 + c.good * 0.4) / total : 0;
  const fc = !failed && c.miss === 0, grade = failed ? "F" : acc >= 0.95 ? (fc ? "S+" : "S") : acc >= 0.88 ? "A" : acc >= 0.78 ? "B" : acc >= 0.65 ? "C" : "D";
  const stars = failed ? 0 : acc >= 0.93 ? 3 : acc >= 0.8 ? 2 : 1, id = G.L.id;
  const newBest = G.score > (prog.best[id] || 0);
  prog.best[id] = Math.max(prog.best[id] || 0, G.score); prog.stars[id] = Math.max(prog.stars[id] || 0, stars); if (!failed) prog.grades[id] = grade; store.set("progress", prog);
  setTimeout(() => {
    const r = document.getElementById("res"); r.style.display = "flex";
    r.innerHTML = `<div class="muted">${G.L.name}</div><h2 style="margin:6px 0">${failed ? "Out of rhythm" : fc ? "Full Combo!" : "Cleared!"}</h2>
      <div class="grade">${grade}</div><div class="stars">${"★".repeat(stars)}${"☆".repeat(3 - stars)}</div>
      <div style="font-size:28px;font-weight:900">${G.score.toLocaleString()}${newBest ? ' <span style="font-size:14px;color:#ffd23d">NEW BEST</span>' : ""}</div>
      <table><tr><td>Perfect</td><td>${c.perfect}</td></tr><tr><td>Great</td><td>${c.great}</td></tr><tr><td>Good</td><td>${c.good}</td></tr><tr><td>Miss</td><td>${c.miss}</td></tr>
      <tr><td>Max combo</td><td>${G.maxCombo}</td></tr><tr><td>Accuracy</td><td>${Math.round(acc * 100)}%</td></tr></table>
      <div class="row" style="width:100%;max-width:360px"><button class="pri" onclick="retry()">Retry</button><button onclick="toMenu()">Menu</button></div>`;
  }, failed ? 600 : 200);
}
function retry() { const L = G.L; stopAudio(); document.getElementById("res").style.display = "none"; start(L); }
function stopAudio() { if (AC) { master.disconnect(); master = AC.createGain(); master.gain.value = 0.55; const comp = AC.createDynamicsCompressor(); master.connect(comp); comp.connect(AC.destination); } }
function toMenu() { stopAudio(); G = null; document.getElementById("res").style.display = "none"; cv.style.display = "none"; document.getElementById("menu").style.display = "block"; renderMenu(); }

function shape(x, y, w, h, kind) {
  ctx.beginPath();
  if (kind === "circle") ctx.arc(x, y, h * 0.9, 0, 7);
  else if (kind === "diamond") { ctx.moveTo(x, y - h); ctx.lineTo(x + w / 2, y); ctx.lineTo(x, y + h); ctx.lineTo(x - w / 2, y); ctx.closePath(); }
  else if (kind === "square") ctx.rect(x - w / 2, y - h, w, h * 2);
  else if (ctx.roundRect) ctx.roundRect(x - w / 2, y - h, w, h * 2, h); else ctx.rect(x - w / 2, y - h, w, h * 2);
}
let lastF = 0, safeEl = null;
const SAFE_TOP = () => { if (!safeEl) { safeEl = document.createElement("div"); safeEl.style.cssText = "position:fixed;top:0;height:env(safe-area-inset-top);visibility:hidden"; document.body.appendChild(safeEl); } return safeEl.offsetHeight; };
function tick(ts) {
  if (!G) return;
  const dt = Math.min(0.05, (ts - (lastF || ts)) / 1000); lastF = ts;
  const S = SKINS.find((s) => s.id === skinId) || SKINS[0], W = innerWidth, H = innerHeight, laneW = W / 4, hitY = H * 0.82;
  // schedule audio 0.35s ahead
  const ahead = AC.currentTime - G.t0 + 0.35;
  while (!G.done && G.nextEv < G.song.events.length && G.song.events[G.nextEv].time < ahead) { const e = G.song.events[G.nextEv++]; play(e, G.t0 + e.time); }
  const t = now();
  if (!G.done) for (const n of G.song.notes) { if (n.state) continue; if (t - n.time > GOOD) judge(n, "miss"); else break; }
  if (!G.done && t > G.song.duration) finish(false);
  // draw
  const g = ctx.createLinearGradient(0, 0, 0, H); g.addColorStop(0, S.top); g.addColorStop(1, S.bot); ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
  const beatPulse = Math.max(0, 1 - ((t % G.song.beat) + G.song.beat) % G.song.beat / G.song.beat * 3);
  for (let l = 0; l < 4; l++) {
    G.press[l] = Math.max(0, G.press[l] - dt);
    ctx.fillStyle = l % 2 ? "rgba(255,255,255,.03)" : "rgba(255,255,255,.06)"; ctx.fillRect(l * laneW, 0, laneW, H);
    if (G.press[l] > 0) { const gr = ctx.createLinearGradient(0, hitY, 0, hitY - H * 0.4); gr.addColorStop(0, S.lanes[l] + "66"); gr.addColorStop(1, S.lanes[l] + "00"); ctx.fillStyle = gr; ctx.fillRect(l * laneW, hitY - H * 0.4, laneW, H * 0.4); }
    ctx.strokeStyle = S.lanes[l]; ctx.lineWidth = 3; ctx.globalAlpha = 0.5 + 0.5 * beatPulse; shape(l * laneW + laneW / 2, hitY, laneW * 0.7, 14, S.shape); ctx.stroke(); ctx.globalAlpha = 1;
  }
  ctx.fillStyle = "rgba(255,255,255,.25)"; ctx.fillRect(0, hitY - 1, W, 2);
  for (const n of G.song.notes) {
    if (n.state === 1) continue;
    const dtn = n.time - t; if (dtn > APPROACH) break; if (dtn < -0.3) continue;
    const y = hitY - (dtn / APPROACH) * hitY;
    ctx.globalAlpha = n.state === 2 ? 0.25 : 1; ctx.fillStyle = S.lanes[n.lane]; ctx.shadowColor = S.lanes[n.lane]; ctx.shadowBlur = 14;
    shape(n.lane * laneW + laneW / 2, y, laneW * 0.66, 13, S.shape); ctx.fill(); ctx.shadowBlur = 0; ctx.globalAlpha = 1;
  }
  for (const f of G.fx) { f.age += dt; const k = f.age / 0.3; ctx.globalAlpha = Math.max(0, 1 - k); ctx.strokeStyle = S.lanes[f.lane]; ctx.lineWidth = 4; ctx.beginPath(); ctx.arc(f.lane * laneW + laneW / 2, hitY, 20 + 50 * k, 0, 7); ctx.stroke(); ctx.globalAlpha = 1; }
  G.fx = G.fx.filter((f) => f.age < 0.3);
  const top = SAFE_TOP() + 40;
  ctx.fillStyle = "#fff"; ctx.font = "900 28px 'Avenir Next',system-ui"; ctx.textAlign = "right"; ctx.fillText(G.score.toLocaleString(), W - 18, top);
  ctx.fillStyle = "rgba(255,255,255,.15)"; ctx.fillRect(18, top - 14, W * 0.35, 8);
  ctx.fillStyle = G.health > 50 ? "#6CFF8F" : G.health > 25 ? "#FFD23D" : "#FF4D5E"; ctx.fillRect(18, top - 14, W * 0.35 * G.health / 100, 8);
  ctx.textAlign = "left"; ctx.font = "700 13px 'Avenir Next',system-ui"; ctx.fillStyle = "rgba(255,255,255,.7)"; ctx.fillText(G.L.name, 18, top + 12);
  const prog01 = Math.min(1, Math.max(0, t / G.song.duration)); ctx.fillStyle = S.accent; ctx.fillRect(0, H - 4, W * prog01, 4);
  if (G.combo >= 5) { ctx.textAlign = "center"; ctx.font = "900 54px 'Avenir Next',system-ui"; ctx.fillStyle = "rgba(255,255,255,.85)"; ctx.fillText(G.combo, W / 2, H * 0.45); ctx.font = "800 14px 'Avenir Next',system-ui"; ctx.fillStyle = S.accent; ctx.fillText("COMBO", W / 2, H * 0.45 + 22); }
  if (G.judge) { G.judge.age += dt; const j = G.judge; if (j.age < 0.5) { ctx.textAlign = "center"; ctx.font = "900 26px 'Avenir Next',system-ui"; ctx.globalAlpha = 1 - j.age * 2; ctx.fillStyle = { perfect: "#FFD23D", great: "#3DE1FF", good: "#8CFF5A", miss: "#FF4D5E" }[j.j]; ctx.fillText(j.j.toUpperCase(), W / 2, hitY - 70 - j.age * 40); ctx.globalAlpha = 1; } }
  if (t < 0) { ctx.textAlign = "center"; ctx.font = "800 18px 'Avenir Next',system-ui"; ctx.fillStyle = "#fff"; ctx.fillText("Tap the lanes as notes cross the line", W / 2, H * 0.5); }
  requestAnimationFrame(tick);
}

// ---------- menu ----------
// ---------- Song Studio: compose your own song from a name + settings ----------
const MOODS = [["Happy", "major"], ["Chill", "dorian"], ["Dreamy", "lydian"], ["Dark", "minor"], ["Exotic", "phrygian"], ["Groovy", "mixolydian"]];
const WORDS_A = ["Midnight", "Electric", "Velvet", "Neon", "Paper", "Golden", "Hollow", "Crystal", "Lunar", "Wild", "Silver", "Static"], WORDS_B = ["Avenue", "Dream", "Signal", "Garden", "Engine", "Tide", "Parade", "Comet", "Mirror", "Fever", "Harbor", "Pulse"];
let jam = store.get("jamDraft", null) || { name: "Midnight Signal", bpm: 112, power: 3, mood: 1, long: false };
function hash32(str) { let h = 2166136261; for (const c of str) { h ^= c.charCodeAt(0); h = Math.imul(h, 16777619); } return h >>> 0; }
function jamLevel(j) {
  const key = `${j.name.trim().toLowerCase()}|${j.bpm}|${j.power}|${j.mood}|${j.long ? 1 : 0}`, h = hash32(key);
  return { id: 2000000 + (h % 1000000), name: j.name.trim() || "Untitled", mood: `Studio · ${MOODS[j.mood][0]}`, bpm: j.bpm, seed: h, bars: j.long ? 34 : 22,
    density: 0.12 + 0.2 * (j.power - 1), chord: Math.min(0.9, 0.15 * j.power + 0.1), scale: MOODS[j.mood][1], root: 55 + (h % 9), jam: { ...j } };
}
function jamLink(j) { const u = new URL(location.href.split("?")[0].split("#")[0]); u.searchParams.set("jam", j.name); u.searchParams.set("bpm", j.bpm); u.searchParams.set("p", j.power); u.searchParams.set("m", j.mood); if (j.long) u.searchParams.set("long", 1); return u.toString(); }
function playJam() {
  if (!jam.name.trim()) jam.name = shuffleName();
  store.set("jamDraft", jam);
  const L = jamLevel(jam), list = store.get("jams", []).filter((x) => jamLevel(x).id !== L.id);
  list.unshift({ ...jam }); store.set("jams", list.slice(0, 8));
  start(L);
}
function shuffleName() { return WORDS_A[Math.floor(Math.random() * WORDS_A.length)] + " " + WORDS_B[Math.floor(Math.random() * WORDS_B.length)]; }
function setJam(k, v) { jam[k] = v; store.set("jamDraft", jam); renderMenu(); }
async function shareJam() {
  const link = jamLink(jam), text = `Play my Tapwave song "${jam.name}" 🎵`;
  try { if (navigator.share) await navigator.share({ text, url: link }); else { await navigator.clipboard.writeText(link); alertCopied(); } } catch {}
}
function alertCopied() { const b = document.getElementById("jamShare"); if (b) { b.textContent = "Link copied!"; setTimeout(() => (b.textContent = "Share song"), 1300); } }
(() => { // open a shared song link
  const q = new URLSearchParams(location.search);
  if (q.get("jam")) { jam = { name: q.get("jam").slice(0, 40), bpm: Math.max(80, Math.min(160, +q.get("bpm") || 112)), power: Math.max(1, Math.min(5, +q.get("p") || 3)), mood: Math.max(0, Math.min(5, +q.get("m") || 0)), long: q.get("long") === "1" }; store.set("jamDraft", jam); setTimeout(() => document.getElementById("studio")?.scrollIntoView({ behavior: "smooth" }), 300); }
})();
function studioHTML() {
  const L = jamLevel(jam), recent = store.get("jams", []);
  return `<h2 id="studio">Song Studio</h2><div class="studio">
    <p class="muted" style="margin-top:0">Name a song and pick a vibe. The same name and settings always make the same song, so you can share it.</p>
    <div class="srow"><input id="jamName" maxlength="40" value="${L.name.replace(/"/g, "&quot;")}" oninput="jam.name=this.value;store.set('jamDraft',jam)"><button onclick="setJam('name',shuffleName())">🎲</button></div>
    <div class="moods">${MOODS.map(([m], i) => `<button class="${jam.mood === i ? "on" : ""}" onclick="setJam('mood',${i})">${m}</button>`).join("")}</div>
    <label>Tempo <b>${jam.bpm} BPM</b></label><input type="range" min="80" max="160" step="2" value="${jam.bpm}" onchange="setJam('bpm',+this.value)">
    <label>Intensity <b>${"●".repeat(jam.power)}${"○".repeat(5 - jam.power)}</b></label><input type="range" min="1" max="5" step="1" value="${jam.power}" onchange="setJam('power',+this.value)">
    <div class="moods"><button class="${jam.long ? "" : "on"}" onclick="setJam('long',false)">Short</button><button class="${jam.long ? "on" : ""}" onclick="setJam('long',true)">Long</button></div>
    <div class="row"><button class="pri" onclick="playJam()">▶ Compose &amp; play</button><button id="jamShare" onclick="shareJam()">Share song</button></div>
    ${prog.best[L.id] ? `<p class="muted">Your best on this song: ${prog.best[L.id].toLocaleString()}${prog.grades[L.id] ? " · " + prog.grades[L.id] : ""}</p>` : ""}
    </div>
    ${recent.length ? `<h2>Your songs</h2>${recent.map((j) => { const R = jamLevel(j); return `<div class="lv" onclick='jam=${JSON.stringify(j).replace(/'/g, "&#39;")};playJam()'><div class="n">♪</div><div class="g"><b>${R.name.replace(/</g, "&lt;")}</b><span class="muted">${R.mood} · ${R.bpm} BPM · ${"●".repeat(j.power)}${"○".repeat(5 - j.power)}</span></div><div class="st"><small>${prog.best[R.id] ? prog.best[R.id].toLocaleString() : ""}</small></div></div>`; }).join("")}` : ""}`;
}
function renderMenu() {
  const unlocked = (i) => i === 0 || (prog.stars[i - 1] || 0) > 0;
  const D = dailyLevel(), row = (L, i, cls = "") => `<div class="lv ${cls} ${L.daily || unlocked(i) ? "" : "locked"}" onclick='start(${JSON.stringify(L)})'>
    <div class="n">${L.daily ? "☀︎" : i + 1}</div><div class="g"><b>${L.name}</b><span class="muted">${L.mood} · ${L.bpm} BPM · ${"●".repeat(difficulty(L))}${"○".repeat(5 - difficulty(L))}</span></div>
    <div class="st">${"★".repeat(prog.stars[L.id] || 0)}${"☆".repeat(3 - (prog.stars[L.id] || 0))}<small>${prog.best[L.id] ? prog.best[L.id].toLocaleString() + (prog.grades[L.id] ? " · " + prog.grades[L.id] : "") : ""}</small></div></div>`;
  document.getElementById("menu").innerHTML = `<div class="wrap"><h1>TAPWAVE</h1><p class="muted">Every song is composed and played live on your phone. Tap the four lanes in time. Turn your ringer on!</p>
    <h2>Daily Remix</h2>${row(D, 0, "daily")}
    <h2>Levels · ★ ${totalStars()} / ${LEVELS.length * 3}</h2>${LEVELS.map((L, i) => row(L, i)).join("")}
    ${studioHTML()}
    <h2>Skins</h2><div class="skins">${SKINS.map((s) => `<div class="skin ${skinId === s.id ? "on" : ""} ${skinUnlocked(s) ? "" : "locked"}" style="background:linear-gradient(${s.top},${s.bot})"
      onclick="${skinUnlocked(s) ? `skinId='${s.id}';store.set('skin',skinId);renderMenu()` : ""}"><div class="dots">${s.lanes.map((c) => `<i style="background:${c}"></i>`).join("")}</div>${s.name}${s.stars ? `<br><span class="muted">${s.stars}★</span>` : ""}</div>`).join("")}</div>
    <h2>Audio offset: <span id="offv">${offsetMs} ms</span></h2>
    <input type="range" min="-150" max="150" step="5" value="${offsetMs}" oninput="offsetMs=+this.value;store.set('offset',offsetMs);document.getElementById('offv').textContent=offsetMs+' ms'">
    <p class="muted">If notes feel late with Bluetooth headphones, move this right. Keyboard: D F J K.</p></div>`;
}
renderMenu();
