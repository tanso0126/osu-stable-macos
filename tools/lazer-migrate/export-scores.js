// lazer realm Score -> osu!stable scores.db + Data/r/*.osr
const Realm = require("realm");
const fs = require("fs");
const path = require("path");

const BOTTLE = process.env.BOTTLE || "osu";
const REALM  = process.env.REALM || path.join(process.env.HOME,
    "Library/Application Support/osu/client.realm");
const crypto = require("crypto");

const LAZER = path.join(process.env.HOME, "Library/Application Support/osu");
const STABLE = path.join(process.env.HOME,
    `Library/Application Support/CrossOver/Bottles/${BOTTLE}/drive_c/osu!`);
const DRY = process.argv.includes("--dry");


const storePath = (h) => path.join(LAZER, "files", h[0], h.slice(0, 2), h);

// ---- osu!.db binary primitives ----
const bufs = [];
const u8  = (v) => bufs.push(Buffer.from([v & 0xff]));
const u16 = (v) => { const b = Buffer.alloc(2); b.writeUInt16LE(Math.max(0, Math.min(65535, v | 0))); bufs.push(b); };
const i32 = (v) => { const b = Buffer.alloc(4); b.writeInt32LE(v | 0); bufs.push(b); };
const i64 = (v) => { const b = Buffer.alloc(8); b.writeBigInt64LE(BigInt(v)); bufs.push(b); };
const str = (s) => {
    if (s === null || s === undefined) return u8(0x00);
    u8(0x0b);
    const d = Buffer.from(String(s), "utf8");
    let n = d.length;
    do { let byte = n & 0x7f; n >>= 7; if (n) byte |= 0x80; u8(byte); } while (n);
    bufs.push(d);
};
// .NET ticks
const ticks = (date) => BigInt(new Date(date).getTime() + 62135596800000) * 10000n;

// ---- lazer mod acronym -> stable bitflag ----
const MOD = {
    NF: 1, EZ: 2, TD: 4, HD: 8, HR: 16, SD: 32, DT: 64, RX: 128, HT: 256,
    NC: 512 | 64, FL: 1024, AT: 2048, SO: 4096, AP: 8192, PF: 16384 | 32,
    "4K": 32768, "5K": 65536, "6K": 131072, "7K": 262144, "8K": 524288,
    FI: 1048576, RD: 2097152, CN: 4194304, TP: 8388608, "9K": 16777216,
    CO: 33554432, "1K": 67108864, "3K": 134217728, "2K": 268435456,
    V2: 536870912, MR: 1073741824,
};
const RULESET = { osu: 0, taiko: 1, fruits: 2, mania: 3 };

const r = new Realm({ path: REALM, readOnly: true });

const byMap = new Map();
const dropped = new Set();
let noReplay = 0, badHash = 0;

for (const s of r.objects("Score")) {
    if (s.DeletePending) continue;
    // NOTE: Score.BeatmapHash is a lazer-only SHA-256.
    // stable looks beatmaps up by the .osu file's MD5, so use BeatmapInfo.MD5Hash.
    const md5 = s.BeatmapInfo && s.BeatmapInfo.MD5Hash;
    if (!md5 || md5.length !== 32) { badHash++; continue; }

    const st = JSON.parse(String(s.Statistics || "{}"));
    let mods = 0;
    for (const m of JSON.parse(s.Mods || "[]")) {
        if (MOD[m.acronym] !== undefined) mods |= MOD[m.acronym];
        else dropped.add(m.acronym);
    }

    // lazer judgements -> stable counters (1:1 for mania)
    const rec = {
        mode: RULESET[s.Ruleset.ShortName] ?? 0,
        md5,
        player: (s.User && s.User.Username) || "Player",
        n300: st.great || 0,
        n100: st.ok || 0,
        n50: st.meh || 0,
        geki: st.perfect || 0,     // mania rainbow 300
        katu: st.good || 0,        // mania 200
        miss: st.miss || 0,
        score: Math.round(s.TotalScore),
        combo: s.MaxCombo || 0,
        perfect: (st.miss || 0) === 0,
        mods,
        date: s.Date,
        onlineId: s.OnlineID > 0 ? s.OnlineID : 0,
        replayHash: s.Files.length ? s.Files[0].File.Hash : null,
    };
    if (!rec.replayHash) noReplay++;
    if (!byMap.has(md5)) byMap.set(md5, []);
    byMap.get(md5).push(rec);
}

// ---- copy replays into Data/r/ and compute their MD5 ----
const replayDir = path.join(STABLE, "Data", "r");
if (!DRY) fs.mkdirSync(replayDir, { recursive: true });
let copied = 0;

for (const list of byMap.values()) {
    for (const rec of list) {
        rec.replayMd5 = "";
        if (!rec.replayHash) continue;
        const src = storePath(rec.replayHash);
        if (!fs.existsSync(src)) { rec.replayHash = null; continue; }
        const data = fs.readFileSync(src);
        rec.replayMd5 = crypto.createHash("md5").update(data).digest("hex");
        const name = `${rec.md5}-${ticks(rec.date)}.osr`;
        if (!DRY) fs.writeFileSync(path.join(replayDir, name), data);
        copied++;
    }
}

// sort each beatmap's scores descending; stable renders them in stored order
for (const list of byMap.values()) list.sort((a, b) => b.score - a.score);

// ---- assemble scores.db ----
i32(20260728);                 // version
i32(byMap.size);               // beatmap count
let total = 0;
for (const [md5, list] of byMap) {
    str(md5);
    i32(list.length);
    for (const s of list) {
        u8(s.mode);
        i32(20260728);
        str(s.md5);
        str(s.player);
        str(s.replayMd5);
        u16(s.n300); u16(s.n100); u16(s.n50);
        u16(s.geki); u16(s.katu); u16(s.miss);
        i32(s.score);
        u16(s.combo);
        u8(s.perfect ? 1 : 0);
        i32(s.mods);
        str("");                // life bar graph
        i64(ticks(s.date));
        i32(-1);                // no compressed replay payload
        i64(s.onlineId);
        total++;
    }
}

const out = Buffer.concat(bufs);
const dbPath = path.join(STABLE, "scores.db");
if (!DRY) {
    if (fs.existsSync(dbPath)) fs.copyFileSync(dbPath, dbPath + ".bak");
    fs.writeFileSync(dbPath, out);
}

console.log(`${DRY ? "[DRY RUN] " : ""}done`);
console.log(`  scores           : ${total} across ${byMap.size} beatmaps`);
console.log(`  replays copied   : ${copied} -> Data/r/`);
console.log(`  without replay   : ${noReplay}`);
console.log(`  skipped (no MD5) : ${badHash}`);
console.log(`  scores.db        : ${(out.length / 1024).toFixed(1)} KB`);
console.log(`  unmapped mods    : ${[...dropped].sort().join(" ") || "(none)"}`);
process.exit(0);
