#!/usr/bin/env node
// Where does every picture, model, sound, song and font come from? Checks the repository against
// docs/ASSET_SOURCES.md, docs/CREDITS.md, data/assets.json and docs/sounds/*.md.
//
//   node tools/asset_sources.js              what is missing, the worst first
//   node tools/asset_sources.js --all        also every file of a long list, and the files that are not in the game
//   node tools/asset_sources.js --commits    also the commit that brought each file without an entry (slow)
//   node tools/asset_sources.js --self-test  plants each fault and checks that it is found
//
// Exit code 1 while something is missing. It needs only Node and git, no packages (Node because the
// Windows laptop has no Python). It reads git's list of files, so it also works where the pictures
// and sounds themselves are not laid out. It opens no web page: it can say that nobody wrote a
// licence down, not whether a written one is right.
//
// It reads these tables of docs/ASSET_SOURCES.md. `*` stops at a folder, `**` does not, {a,b} is a choice.
//   "Every file, by folder"          | `files` | what and from where | licence | name owed | proof |
//   "Missing: source or licence"     | `files` | what is missing | commit | what its message says |
//   "| Recording | Author | Source |" one row for each outside recording that is mixed into a sound
'use strict';
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const ROOT = path.join(__dirname, '..');
const KINDS = {
  picture: ['png', 'jpg', 'jpeg', 'webp', 'svg', 'gif', 'bmp', 'tga', 'exr', 'hdr', 'ico'],
  model: ['glb', 'gltf', 'bin', 'obj', 'fbx', 'blend', 'res'],
  sound: ['ogg', 'wav', 'mp3', 'flac'],
  font: ['ttf', 'otf', 'woff', 'woff2', 'fnt'],
  archive: ['zip'],
};
const KIND = {};
for (const k of Object.keys(KINDS)) for (const e of KINDS[k]) KIND[e] = k;
// Licences that let us use a thing only if its maker is named or its notice travels with it.
const NAME_OWED = /\b(OFL|MIT|BSD|Apache|ISC|zlib|CC[- ]BY|GPL|LGPL|MPL)\b/i;
// Licences the game cannot be sold with.
const NO_SALE = /non-?commercial|not for sale|personal use|\bNC\b|\bunknown\b/i;
// Words in a shader that name somebody else's code, and the constants of three much copied hashes.
const TELLS = /quilez|\biq\b|hoskins|gustavson|shadertoy|godotshaders|(copied|taken|ported|adapted) from|https?:\/\/(?!www\.w3\.org)|copyright|licen[cs]ed/i;
const HASH = /(^|\D)0?\.(1031|3183099)\b|\b43758\.5453/;

const ext = (f) => f.split('.').pop().toLowerCase();
const cells = (line) => line.trim().replace(/^\||\|$/g, '').split('|').map((c) => c.trim());

/** A path pattern as a test: * within a folder, ** across folders, {a,b} a choice. */
function pattern(p) {
  let out = '';
  let depth = 0;
  for (let i = 0; i < p.length; i++) {
    const c = p[i];
    if (c === '*' && p[i + 1] === '*') { out += '.*'; i++; }
    else if (c === '*') out += '[^/]*';
    else if (c === '{') { out += '(?:'; depth++; }
    else if (c === '}' && depth) { out += ')'; depth--; }
    else if (c === ',' && depth) out += '|';
    else out += c.replace(/[.+?^${}()|[\]\\]/g, '\\$&');
  }
  return new RegExp('^' + out + '$');
}

/** The rows of the table under a heading that begins with `title`. */
function table(md, title) {
  const rows = [];
  let inside = false;
  for (const line of md.split(/\r?\n/)) {
    if (/^#+ /.test(line)) inside = line.replace(/^#+ /, '').startsWith(title);
    else if (inside && line.startsWith('|') && !/^\|\s*(-{3}|Files\b)/.test(line)) {
      const c = cells(line);
      rows.push({ cells: c, patterns: [...c[0].matchAll(/`([^`]+)`/g)].map((m) => m[1]) });
    }
  }
  return rows;
}

/** freesound id -> {title, author} of every "| Recording | Author | https://freesound.org/... |" row. */
function listed(md) {
  const out = new Map();
  for (const m of md.matchAll(/^\|([^|]+)\|([^|]*)\|\s*https:\/\/freesound\.org\/people\/[^/|]+\/sounds\/(\d+)\/?/gm))
    out.set(m[3], { title: m[1].trim(), author: m[2].trim() });
  return out;
}

/** freesound id -> the line numbers where a recipe file really mixes it. A name that is given a
 *  recording and then never used does not count. `outer` holds the names of build_sounds.py; only
 *  those the file imports count (an area may have a function called glass of its own). */
function mixed(text, outer = {}) {
  const lines = text.split(/\r?\n/).map((l) => l.replace(/#(?![0-9a-f]{6}).*$/i, ''));
  const names = {};
  const out = new Map();
  const add = (id, n) => out.set(id, [...(out.get(id) || []), n + 1]);
  const given = new Set();
  lines.forEach((l, n) => {
    const m = l.match(/^\s*([A-Za-z_]\w*(?:\s*,\s*[A-Za-z_]\w*)*)\s*=\s*(.*)$/);
    const ids = m && !/\blambda\b/.test(m[2]) ? [...m[2].matchAll(/\bfs\((\d+)\)/g)].map((x) => x[1]) : [];
    const who = m ? m[1].split(',').map((s) => s.trim()) : [];
    if (ids.length && ids.length === who.length) {
      given.add(n);
      who.forEach((w, i) => { names[w] = ids[i]; });
    }
  });
  const all = { ...names };
  for (const m of text.matchAll(/^from build_sounds import (\([^)]*\)|.*)$/gm))
    for (const w of m[1].match(/[A-Za-z_]\w*/g) || []) if (Object.hasOwn(outer, w) && !Object.hasOwn(names, w)) all[w] = outer[w];
  lines.forEach((l, n) => {
    if (given.has(n) || /^\s*(from|import)\b/.test(l)) return;
    for (const m of l.matchAll(/\bfs\((\d+)\)|\b[A-Za-z_]\w*\((\d{5,7})\b/g)) add(m[1] || m[2], n);
    for (const w of l.match(/[A-Za-z_]\w*/g) || []) if (Object.hasOwn(all, w)) add(all[w], n);
  });
  return { used: out, names };
}


/** Compares everything. `files` is a list of paths, `read(path)` gives a text or null. */
function audit(files, read) {
  const need = (p) => { const t = read(p); if (t === null) throw new Error('cannot read ' + p); return t; };
  const sources = need('docs/ASSET_SOURCES.md');
  const credits = need('docs/CREDITS.md');
  const has = new Set(files);
  const r = { stops: [], unlisted: [], known: [], noFile: [], recordings: [], names: [], screen: [], notes: [], aside: [], count: {} };

  // --- What goes into the game: not the folders Godot ignores, not what every export leaves out.
  const ignored = files.filter((f) => f.endsWith('/.gdignore')).map((f) => f.slice(0, -9));
  const left = [...(read('export_presets.cfg') || '').matchAll(/^exclude_filter="([^"]*)"/gm)]
    .map((m) => m[1].split(',').map((s) => s.trim()).filter(Boolean));
  const always = left.length ? left[0].filter((p) => left.every((l) => l.includes(p))) : [];
  const out = always.map((p) => pattern(p.replace(/\*+/g, '**')));  // Godot's * also crosses folders
  const inGame = (f) => !ignored.some((d) => f.startsWith(d)) && !out.some((p) => p.test(f));

  const assets = files.filter((f) => KIND[ext(f)]);
  const game = assets.filter(inGame);
  for (const f of game) r.count[KIND[ext(f)]] = (r.count[KIND[ext(f)]] || 0) + 1;
  r.total = game.length;
  r.elsewhere = assets.length - game.length;

  // --- The two tables of ASSET_SOURCES.md.
  const entries = table(sources, 'Every file, by folder');
  const missing = table(sources, 'Missing: source or licence');
  for (const e of [...entries, ...missing]) {
    e.files = new Set();
    for (const p of e.patterns) {
      const test = pattern(p);
      const hit = files.filter((f) => test.test(f));
      hit.forEach((f) => e.files.add(f));
      if (!hit.length) r.noFile.push(p + '  (docs/ASSET_SOURCES.md)');
    }
  }
  const claimed = new Set(entries.flatMap((e) => [...e.files]));
  const open = new Set(missing.flatMap((e) => [...e.files]));
  for (const m of missing) r.known.push({ what: m.cells, n: m.files.size, inGame: [...m.files].some(inGame) || !m.files.size });
  for (const f of assets) if (!claimed.has(f) && !open.has(f)) (inGame(f) ? r.unlisted : r.aside).push(f);

  // --- Licences: what cannot be sold, what asks for a name.
  r.outside = 0;
  for (const e of entries) {
    const [, what, licence = '', name = ''] = e.cells;
    const shipped = [...e.files].filter(inGame);
    if (licence === '') r.unlisted.push(e.cells[0] + '  has a row, but no licence in it');
    if (!/^own\b/i.test(licence)) r.outside += shipped.filter((f) => KIND[ext(f)]).length;
    if (shipped.length && NO_SALE.test(licence))
      r.stops.push(`${shipped.length} file(s), "${licence}": ${what}\n${shipped.map((f) => '      ' + f).join('\n')}`);
    if (!shipped.length || !NAME_OWED.test(licence)) continue;
    const who = name.replace(/`/g, '');
    if (!who || who === '-') r.names.push(`${e.cells[0]}: ${licence} asks for a name, and the row has none`);
    else for (const n of who.split(',').map((s) => s.trim()))
      if (!credits.includes(n)) r.names.push(`${n} (${licence}) is not in docs/CREDITS.md: ${e.cells[0]}`);
  }

  // --- Poly Haven: a folder, a line in data/assets.json and a row in CREDITS.md for each.
  const manifest = JSON.parse(need('data/assets.json'));
  for (const kind of ['model', 'texture']) {
    const dir = `art/vendor/polyhaven/${kind}s/`;
    const disk = new Set(files.filter((f) => f.startsWith(dir)).map((f) => f.slice(dir.length).split('/')[0]));
    const list = new Set(manifest[`polyhaven_${kind}s`] || []);
    const rows = new Set([...credits.matchAll(new RegExp('\\(`([^`/]+)`\\) \\| ' + kind + ' \\|', 'g'))].map((m) => m[1]));
    for (const a of disk) {
      if (!list.has(a)) r.unlisted.push(`${dir}${a}/  is not in data/assets.json`);
      if (!rows.has(a)) r.unlisted.push(`${dir}${a}/  has no row in docs/CREDITS.md`);
    }
    for (const a of list) if (!disk.has(a)) r.noFile.push(`${a}  (data/assets.json, ${kind})`);
    for (const a of rows) if (!disk.has(a)) r.noFile.push(`${a}  (docs/CREDITS.md, ${kind})`);
  }
  for (const v of manifest.vendored || []) {
    if (!has.has(v.path)) r.noFile.push(`${v.path}  (data/assets.json, vendored)`);
    if (!credits.includes('`' + v.path + '`')) r.unlisted.push(`${v.path}  has no row in docs/CREDITS.md`);
  }

  // --- Recorded sounds: each recording a recipe mixes has a row with its author and address.
  const main = need('tools/build_sounds.py');
  const beds = need('tools/build_planet_sounds.py');
  const shared = mixed(main).names;
  const compare = (tools, doc) => {
    const rows = listed(need(doc));
    const used = new Set();
    for (const t of tools) for (const [id, at] of mixed(need(t), t === tools[0] && tools.length > 1 ? {} : shared).used) {
      used.add(id);
      const row = rows.get(id);
      if (!row) r.recordings.push(`freesound ${id}, mixed by ${t}:${at[0]}, has no row in ${doc}: author and licence unknown`);
      else if (!row.author) r.recordings.push(`freesound ${id} has no author in ${doc}`);
    }
    for (const [id, row] of rows) if (!used.has(id)) r.noFile.push(`freesound ${id}, "${row.title}"  (${doc}): no recipe mixes it`);
    r.count.recordings = r.count.recordings || new Set();
    used.forEach((id) => r.count.recordings.add(id));
  };
  compare(['tools/build_sounds.py', 'tools/build_planet_sounds.py'], 'docs/ASSET_SOURCES.md');
  for (const f of files) {
    const area = (f.match(/^tools\/sounds\/(\w+)\.py$/) || [])[1];
    if (area) compare([f], `docs/sounds/${area}.md`);
  }
  r.count.recordings = r.count.recordings.size;
  const tables = {};
  for (const f of game) {
    const s = f.match(/^audio\/(sfx|planets)\/(?:(\w+)\/)?([\w-]+?)(?:_\d+)?\.(?:ogg|wav)$/);
    if (!s) continue;
    let known;
    if (s[1] === 'planets') known = new RegExp(`"${s[3]}":`).test(beds);
    else if (!s[2]) known = new RegExp(`\\b${s[3]}\\b`).test(main);
    else {
      const p = `data/sounds/${s[2]}.json`;
      tables[p] = tables[p] || new Set(Object.values(JSON.parse(read(p) || '{"sounds":{}}').sounds).flat());
      known = tables[p].has(f.slice('audio/sfx/'.length));
    }
    if (!known) r.recordings.push(`${f}: no recipe says which recordings it is made of`);
  }

  // --- Songs: the ledger of music rights.
  const ledger = Object.values(JSON.parse(read('docs/steam/music_rights.json') || '{}'));
  for (const f of game.filter((g) => g.startsWith('audio/songs/'))) {
    const s = ledger.find((l) => l.file === f.split('/').pop());
    if (!s) r.unlisted.push(`${f}  is not in docs/steam/music_rights.json`);
    else if (s.status !== 'cleared' && !NO_SALE.test(s.status) && s.status !== 'personal use only')
      r.notes.push(`${f}: "${s.status}" (tools/steam/check_release.py holds it back until it says cleared)`);
  }

  // --- Shaders: code that names somebody else.
  const shaders = files.filter((f) => /\.(gdshader|gdshaderinc)$/.test(f) && inGame(f));
  r.count.shader = shaders.length;
  const hashed = [];
  for (const f of shaders) {
    const t = read(f);
    if (t === null) continue;
    const tell = t.split(/\r?\n/).findIndex((l) => TELLS.test(l));
    if (tell >= 0 && !claimed.has(f) && !open.has(f)) r.unlisted.push(`${f}:${tell + 1}  "${t.split(/\r?\n/)[tell].trim().slice(0, 90)}"`);
    if (HASH.test(t)) hashed.push(f);
  }
  r.hashed = hashed;

  // --- The page in the game (Settings > Gameplay > Licenses, ui/licenses_page.gd) is made from CREDITS.md.
  const page = read('ui/licenses_page.gd') || '';
  const texts = [...page.matchAll(/"res:\/\/([^"]+\.txt)"/g)].map((m) => m[1]);
  for (const t of texts) if (!has.has(t)) r.screen.push(`${t} is asked for by ui/licenses_page.gd and is not there`);
  for (const f of files.filter((g) => /\/OFL[^/]*\.txt$/.test(g) && inGame(g)))
    if (!texts.includes(f)) r.screen.push(`${f} is in the game, but the page does not show it`);
  for (const f of game.filter((g) => KIND[ext(g)] === 'font')) {
    const dir = f.slice(0, f.lastIndexOf('/') + 1);
    if (!files.some((g) => g.startsWith(dir) && /\/OFL[^/]*\.txt$/.test(g))) r.screen.push(`${f}: no licence text lies beside it`);
  }
  for (const line of credits.split(/\r?\n/)) {
    if (!line.startsWith('| ') || /^\| Asset|^\|-/.test(line)) continue;
    const c = cells(line);
    if (c.length < 5 || c.slice(0, 5).some((x) => !x)) r.screen.push(`a row of docs/CREDITS.md has an empty field: ${line.slice(0, 90)}`);
    else if (!/polyhaven\.com|quaternius\.com/.test(c[4])) r.screen.push(`"${c[0]}" would stand under POLY HAVEN on the page, but comes from ${c[4]}`);
  }
  return r;
}


function list(title, rows, all, max = 12) {
  console.log(`\n${title}: ${rows.length}`);
  for (const x of all ? rows : rows.slice(0, max)) console.log('  ' + x);
  if (!all && rows.length > max) console.log(`  ... and ${rows.length - max} more (--all)`);
}

/** Folder -> how many of these files are in it. */
function folders(rows) {
  const n = {};
  for (const f of rows) { const d = f.split('/').slice(0, 2).join('/'); n[d] = (n[d] || 0) + 1; }
  return Object.entries(n).sort((a, b) => b[1] - a[1]).map(([d, c]) => `${c}  ${d}`);
}

function commits(rows) {
  const paths = rows.map((l) => l.split('  ')[0].replace(/:\d+$/, '')).filter((p) => !p.includes('`'));
  for (const p of paths) {
    const t = execFileSync('git', ['log', '--diff-filter=A', '--date=short', '--format=%h %ad %s', '--', p], { cwd: ROOT, encoding: 'utf8' });
    console.log(`  ${p}: ${t.trim().split('\n').pop() || 'not committed yet'}`);
  }
}

function main(args) {
  const all = args.includes('--all');
  const files = execFileSync('git', ['ls-files', '-z'], { cwd: ROOT, encoding: 'utf8', maxBuffer: 1 << 26 }).split('\0').filter(Boolean);
  const read = (p) => { try { return fs.readFileSync(path.join(ROOT, p), 'utf8'); } catch { return null; } };
  const r = audit(files, read);
  const c = r.count;
  console.log(`In the game: ${r.total} files (${c.picture} pictures, ${c.model} model files, ${c.sound} sounds and songs, ${c.font} fonts) and ${c.shader} shaders.`);
  console.log(`${r.outside} of the files are from outside or mixed from outside recordings (${c.recordings} recordings).`);
  list('STOPS A RELEASE: the licence does not allow selling it', r.stops, true);
  list('Files with no entry', r.unlisted, all, 40);
  if (args.includes('--commits') && r.unlisted.length) { console.log('  brought in by:'); commits(r.unlisted); }
  list('Recordings with no entry', r.recordings, all, 40);
  list('Known to be missing (docs/ASSET_SOURCES.md)', r.known.map((k) =>
    `${k.inGame ? '' : '(not in the game) '}${k.what[0]}\n      ${k.what[1]}\n      brought in by ${k.what[2]}`), true);
  list('Licences that ask for a name docs/CREDITS.md does not have', r.names, true);
  list('The page in the game (Settings, Licenses)', r.screen, true);
  list('Entries with no file', r.noFile, all, 40);
  list('Songs of our own that nobody has cleared yet', r.notes, all, 3);
  list('Shaders with a copied random-number formula (see the list of what is missing)', r.hashed, all, 0);
  if (all) list('Not in the game and without an entry, by folder', folders(r.aside), true);
  else console.log(`\nNot in the game: ${r.elsewhere} more files, ${r.aside.length} without an entry (--all counts them by folder).`);
  const bad = r.stops.length + r.unlisted.length + r.recordings.length + r.known.filter((k) => k.inGame).length + r.names.length + r.screen.length + r.noFile.length;
  console.log(bad ? `\nMISSING: ${bad} things to settle.` : '\nOK: every file in the game has a source and a licence.');
  return bad ? 1 : 0;
}


function selfTest() {
  const base = {
    'export_presets.cfg': 'exclude_filter="tests/*, addons/gut/*"\n',
    'docs/ASSET_SOURCES.md': '## Every file, by folder\n\n| Files | What | Licence | Name owed | Proof |\n|---|---|---|---|---|\n'
      + '| `art/own/*.png` | ours | own | - | x |\n| `ui/fonts/A.ttf` | a font | OFL 1.1 | Letter Maker | x |\n| `audio/songs/s.mp3` | a song | own | - | x |\n'
      + '| `audio/sfx/*.wav` | mixes | CC0 1.0 | - | x |\n\n## Recorded\n\n| Recording | Author | Source |\n|---|---|---|\n| Bang | ann | https://freesound.org/people/ann/sounds/11111/ |\n',
    'docs/CREDITS.md': '| Asset | Type | Author(s) | License | Source |\n|---|---|---|---|---|\n| Can (`can`) | model | Bo | CC0 | https://polyhaven.com/a/can |\n\n## Fonts\nA by Letter Maker.\n',
    'data/assets.json': '{"polyhaven_models": ["can"], "polyhaven_textures": []}',
    'docs/steam/music_rights.json': '{"x": {"file": "s.mp3", "status": "cleared"}}',
    'tools/build_sounds.py': 'BANG, SPARE = fs(11111), fs(22222)  # one is never mixed\nR["bang"] = L(BANG)\n',
    'tools/build_planet_sounds.py': 'LOOPS = {}\n',
    'ui/licenses_page.gd': '"res://ui/fonts/OFL_A.txt"',
    'art/a.gdshader': 'shader_type spatial;\n',
    'ui/fonts/OFL_A.txt': '', 'ui/fonts/A.ttf': '', 'art/own/a.png': '', 'audio/songs/s.mp3': '', 'audio/sfx/bang_1.wav': '',
    'art/vendor/polyhaven/models/can/can.gltf': '', 'addons/gut/x.png': '', 'docs/pics/.gdignore': '', 'docs/pics/b.png': '',
  };
  base['docs/ASSET_SOURCES.md'] = base['docs/ASSET_SOURCES.md'].replace('| `audio/sfx', '| `art/vendor/polyhaven/**` | Poly Haven | CC0 1.0 | - | x |\n| `audio/sfx');
  const run = (change) => {
    const t = { ...base };
    for (const [k, v] of Object.entries(change)) if (v === null) delete t[k]; else t[k] = typeof v === 'function' ? v(t[k] || '') : v;
    return audit(Object.keys(t), (p) => (p in t ? t[p] : null));
  };
  const swap = (a, b) => (t) => { if (!t.includes(a)) throw new Error('self-test: nothing to change: ' + a); return t.replace(a, b); };
  const lists = ['stops', 'unlisted', 'recordings', 'known', 'names', 'screen', 'noFile'];
  const tests = [
    ['a whole repository', {}, null],
    ['a new picture', { 'art/new.png': '' }, 'unlisted'],
    ['a new font', { 'ui/fonts/B.ttf': '' }, 'unlisted'],
    ['a picture only for tests', { 'tests/new.png': '' }, null],
    ['a picture Godot ignores', { 'docs/pics/new.png': '' }, null],
    ['an entry whose file is gone', { 'art/own/a.png': null }, 'noFile'],
    ['a song that may not be sold', { 'docs/ASSET_SOURCES.md': swap('a song | own', 'a song | personal, non-commercial use only') }, 'stops'],
    ['a song nobody looked at', { 'docs/steam/music_rights.json': '{}' }, 'unlisted'],
    ['a font whose maker is not named', { 'docs/CREDITS.md': swap('Letter Maker', 'somebody') }, 'names'],
    ['CC BY without a name', { 'docs/ASSET_SOURCES.md': swap('ours | own', 'theirs | CC BY 4.0') }, 'names'],
    ['a recording that is not listed', { 'tools/build_sounds.py': swap('L(BANG)', 'L(BANG), L(fs(33333))') }, 'recordings'],
    ['a recording under a name', { 'tools/build_sounds.py': swap('L(BANG)', 'L(BANG), L(SPARE)') }, 'recordings'],
    ['a listed recording nobody mixes', { 'tools/build_sounds.py': swap('L(BANG)', 'bang') }, 'noFile'],
    ['an area with a listed recording', { 'tools/sounds/tv.py': 'from build_sounds import L, BANG\nR["x"] = L(BANG)\n', 'docs/sounds/tv.md': '| Bang | ann | https://freesound.org/people/ann/sounds/11111/ |\n' }, null],
    ['an area that mixes an unlisted one', { 'tools/sounds/tv.py': 'from build_sounds import L, BANG\nR["x"] = L(BANG)\n', 'docs/sounds/tv.md': '' }, 'recordings'],
    ['an area with a word like a name', { 'tools/sounds/tv.py': 'from build_sounds import L\nBANG = 3\n', 'docs/sounds/tv.md': '' }, null],
    ['a sound without a recipe', { 'audio/sfx/boom_1.wav': '' }, 'recordings'],
    ['a Poly Haven folder nobody listed', { 'art/vendor/polyhaven/models/tin/tin.gltf': '' }, 'unlisted'],
    ['a listed Poly Haven thing that is gone', { 'art/vendor/polyhaven/models/can/can.gltf': null }, 'noFile'],
    ['a shader that names its source', { 'art/a.gdshader': '// from shadertoy\n' }, 'unlisted'],
    ['a licence text the page does not show', { 'ui/licenses_page.gd': '' }, 'screen'],
    ['a row under the wrong heading', { 'docs/CREDITS.md': swap('https://polyhaven.com/a/can', 'https://example.org/can') }, 'screen'],
    ['a row of what is missing', { 'docs/ASSET_SOURCES.md': (t) => t + '\n## Missing: source or licence\n\n| Files | What | Commit | Message |\n|---|---|---|---|\n| `art/new.png` | who drew it | abc | none |\n', 'art/new.png': '' }, 'known'],
  ];
  let bad = 0;
  for (const [name, change, want] of tests) {
    const r = run(change);
    const got = lists.filter((l) => r[l].length);
    const ok = want === null ? !got.length : got.includes(want);
    if (!ok) bad++;
    console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}: ${got.length ? got.join(', ') : 'nothing found'}`);
  }
  console.log(bad ? `${bad} of ${tests.length} FAILED` : `${tests.length} checks passed`);
  return bad ? 1 : 0;
}

const argv = process.argv.slice(2);
process.exitCode = argv.includes('--self-test') ? selfTest() : main(argv);
