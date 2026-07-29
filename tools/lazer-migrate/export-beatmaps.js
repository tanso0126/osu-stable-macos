// lazer realm -> rebuild osu!stable Songs/ folders
// lazer stores files under their hash, so the realm's Filename<->Hash map is
// the only way to reconstruct real folders.
const Realm = require("realm");
const fs = require("fs");
const path = require("path");

const BOTTLE = process.env.BOTTLE || "osu";
const REALM  = process.env.REALM || path.join(process.env.HOME,
    "Library/Application Support/osu/client.realm");

const LAZER = path.join(process.env.HOME, "Library/Application Support/osu");
const SONGS = path.join(process.env.HOME,
    `Library/Application Support/CrossOver/Bottles/${BOTTLE}/drive_c/osu!/Songs`);
const DRY = process.argv.includes("--dry");


const storePath = (hash) => path.join(LAZER, "files", hash[0], hash.slice(0, 2), hash);

// strip characters Windows/wine cannot use in a path
const clean = (s) => (s || "")
    .replace(/[\\/:*?"<>|]/g, "")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, 90);

const r = new Realm({ path: REALM, readOnly: true });
const sets = r.objects("BeatmapSet");

let done = 0, skipped = 0, missing = 0, bytes = 0;
const used = new Set();

for (const s of sets) {
    if (s.DeletePending) { skipped++; continue; }
    if (s.Protected)     { skipped++; continue; }   // lazer's bundled tutorial/intro
    if (!s.Beatmaps.length || !s.Files.length) { skipped++; continue; }

    const m = s.Beatmaps[0].Metadata;
    const id = s.OnlineID > 0 ? s.OnlineID : `L${s.ID}`.slice(0, 10);
    let name = `${id} ${clean(m.Artist)} - ${clean(m.Title)}`.trim();
    while (used.has(name.toLowerCase())) name += "_";
    used.add(name.toLowerCase());

    const dest = path.join(SONGS, name);
    let wrote = 0;
    for (const f of s.Files) {
        const src = storePath(f.File.Hash);
        if (!fs.existsSync(src)) { missing++; continue; }
        const out = path.join(dest, f.Filename);
        if (!out.startsWith(dest)) continue;              // refuse path traversal
        if (!DRY) {
            fs.mkdirSync(path.dirname(out), { recursive: true });
            fs.copyFileSync(src, out);
        }
        bytes += fs.statSync(src).size;
        wrote++;
    }
    if (wrote) done++;
    if (done % 40 === 0 && wrote) process.stdout.write(`  ${done} sets...\n`);
}

console.log(`\n${DRY ? "[DRY RUN] " : ""}done`);
console.log(`  beatmap sets     : ${done}`);
console.log(`  skipped          : ${skipped} (deleted / lazer built-ins)`);
console.log(`  missing files    : ${missing}`);
console.log(`  size             : ${(bytes / 1024 / 1024 / 1024).toFixed(2)} GB`);
console.log(`  target           : ${SONGS}`);
process.exit(0);
