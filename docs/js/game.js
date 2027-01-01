// The tidying game: catch what falls, carry it in a wobbly pile, pass its folder.
import { drawOppy, WIDTH, HEIGHT } from "./robot.js";
import { ITEM, KINDS, drawFolder, drawGround, drawItem, drawSky, drawSun } from "./scene.js";

const TUNE = {
  round: 60, speed: 250, accel: 950, maxPile: 9, step: 11, push: 0.0122,
  gravity: 210, maxFall: 120, magnetTime: 6, magnetReach: 95, startMess: 5,
};
const NAMES = Object.keys(KINDS);
const pick = (list) => list[Math.floor(Math.random() * list.length)];
const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));

export class Game {
  /** `on` receives events: catch, tidy, topple, bug, magnet, end. */
  constructor(on = {}) {
    this.on = on;
    this.input = { dir: 0, target: null };
    this.resize(560, 315);
    this.reset(true);
  }

  /** `w` is the playing field; `full` is the whole picture, with the field in its middle. */
  resize(w, h, { full = w, ground = 20 } = {}) {
    const from = this.w, floor = Math.round(h - ground);
    Object.assign(this, { w, h, full, pad: Math.round((full - w) / 2), floor, folderY: floor - 145 });
    this.folders = NAMES.map((kind, i) => ({ kind, x: Math.round(w * (0.15 + 0.35 * i)), pulse: 0 }));
    const layer = (paint) => {
      const c = Object.assign(document.createElement("canvas"), { width: full, height: h });
      paint(c.getContext("2d"));
      return c;
    };
    this.sky = layer((c) => drawSky(c, full, floor));
    this.ground = layer((c) => drawGround(c, full, h, floor));
    if (from && this.items) {
      const k = w / from;
      this.x *= k;
      for (const i of [...this.items, ...this.flying]) i.x *= k;
      for (const i of this.items) if (i.rest) i.y = this.floor - ITEM / 2;
    }
  }

  reset(auto = false) {
    Object.assign(this, {
      auto, over: false, t: 0, left: TUNE.round, score: 0, tidied: 0, best: 0, x: this.w / 2, v: 0, roll: 0,
      tilt: 0, spin: 0, pile: [], items: [], flying: [], notes: [], spawnIn: 0.6, magnet: 0, mood: "idle", moodLeft: 0, spawned: 0,
    });
    for (let i = 0; i < TUNE.startMess; i++) {
      this.items.push({ kind: NAMES[i % 3], x: this.w * (0.08 + 0.84 * Math.random()), y: this.floor - ITEM / 2, vx: 0, vy: 0, a: 0, rest: true });
    }
  }

  get messy() { return this.items.filter((i) => KINDS[i.kind]).length + this.pile.length; }

  update(dt) {
    if (this.over) return;
    this.t += dt;
    if (!this.auto) this.left = Math.max(0, this.left - dt);
    this.move(dt);
    this.spawn(dt);
    this.fall(dt);
    this.deliver();
    this.fly(dt);
    this.magnet = Math.max(0, this.magnet - dt);
    this.moodLeft -= dt;
    if (this.moodLeft <= 0) this.mood = Math.abs(this.v) > 20 ? "working" : "idle";
    if (this.left === 0) {
      this.over = true;
      this.mood = "success";
      this.on.end?.(this);
    }
  }

  move(dt) {
    if (this.auto) this.autopilot();
    const { dir, target } = this.input;
    let want = dir * TUNE.speed;
    if (!dir && target !== null) want = clamp((target - this.x) * 5, -TUNE.speed, TUNE.speed);
    const change = clamp(want - this.v, -TUNE.accel * dt, TUNE.accel * dt);
    this.v += change;
    this.x += this.v * dt;
    const edge = 30;
    if (this.x < edge || this.x > this.w - edge) {
      this.x = clamp(this.x, edge, this.w - edge);
      this.v = 0;
    }
    this.roll += this.v * dt;

    // The pile is a spring that gets softer as it grows, and a tall one falls sooner.
    const n = this.pile.length, stiff = 62 / (1 + n * 0.2);
    this.spin += (-this.tilt * stiff - this.spin * 4.2 - (change / dt) * TUNE.push) * dt;
    this.tilt += this.spin * dt;
    if (!n) this.tilt *= 0.8;
    else if (Math.abs(this.tilt) > 0.75 - 0.035 * n) this.topple(n, "topple");
  }

  /** Where the pile's item `i` sits; i = pile.length is the next free spot. */
  spot(i) {
    let x = this.x, y = this.floor - HEIGHT + 2, angle = 0;
    for (let k = 0; k <= i; k++) {
      angle = (this.tilt * (k + 1)) / Math.max(3, this.pile.length);
      x += Math.sin(angle * 1.6) * TUNE.step;
      y -= Math.cos(angle * 1.6) * TUNE.step;
    }
    return { x, y: y + 3, angle: angle * 1.6 };
  }

  spawn(dt) {
    this.spawnIn -= dt;
    if (this.spawnIn > 0) return;
    const progress = this.auto ? 0 : this.t / TUNE.round;
    this.spawnIn = (1.25 - 0.65 * progress) * (0.8 + Math.random() * 0.4);
    this.spawned++;
    let kind = pick(NAMES);
    if (!this.auto && this.spawned % 13 === 9) kind = "magnet";
    else if (!this.auto && this.t > 10 && Math.random() < 0.1 + 0.08 * progress) kind = "bug";
    // The demo behind the title stays calm.
    if (this.auto && this.messy > 9) return;
    this.items.push({ kind, x: 20 + Math.random() * (this.w - 40), y: -12, vx: 0, vy: 30, a: 0, rest: false });
  }

  fall(dt) {
    const top = this.spot(this.pile.length), full = this.pile.length >= TUNE.maxPile;
    this.items = this.items.filter((i) => {
      const good = i.kind !== "bug";
      if (i.rest) {
        if (i.kind === "bug") {
          i.x += (i.x < this.w / 2 ? -1 : 1) * 70 * dt;
          return i.x > -12 - this.pad && i.x < this.w + this.pad + 12;
        }
        if (i.kind === "magnet" && (i.age = (i.age ?? 0) + dt) > 5) return false;
      } else {
        i.vy = Math.min(i.vy + TUNE.gravity * dt, TUNE.maxFall * Math.max(1, this.h / 400));
        i.x = clamp(i.x + i.vx * dt, 8, this.w - 8);
        i.y += i.vy * dt;
        i.a += i.vx * 0.03 * dt;
        if (i.y >= this.floor - ITEM / 2) Object.assign(i, { y: this.floor - ITEM / 2, rest: true, a: 0 });
      }
      if (this.magnet && good && !full && i.kind !== "magnet") {
        const dx = top.x - i.x, dy = top.y - i.y, d = Math.hypot(dx, dy);
        if (d < TUNE.magnetReach) {
          i.rest = false;
          i.x += (dx / d) * 260 * dt;
          i.y += (dy / d) * 260 * dt;
        }
      }
      i.hold = Math.max(0, (i.hold ?? 0) - dt);
      const onTop = Math.abs(i.x - top.x) < 19 && Math.abs(i.y - top.y) < 12;
      const onBody = Math.abs(i.x - this.x) < 24 && i.y > this.floor - HEIGHT + 8;
      if (i.hold || !(onTop || onBody)) return true;
      return this.touch(i, full);
    });
  }

  /** Returns true when the item stays in the world. */
  touch(item, full) {
    if (item.kind === "bug") {
      if (item.rest) return true;
      this.topple(Math.min(3, this.pile.length), "bug");
      return false;
    }
    if (item.kind === "magnet") {
      this.magnet = TUNE.magnetTime;
      this.say("Magnet!", this.x, this.floor - 90, "#ffe891");
      this.feel("listening", 0.8);
      this.on.magnet?.(this);
      return false;
    }
    if (full) return true;
    this.pile.push({ kind: item.kind, pop: 1 });
    this.on.catch?.(this);
    return false;
  }

  topple(count, why) {
    const lost = Array.from({ length: count }, (_, k) => this.spot(this.pile.length - count + k));
    this.pile.splice(this.pile.length - count, count).forEach((p, k) => {
      const away = Math.sign(this.tilt || Math.random() - 0.5);
      this.items.push({ kind: p.kind, x: lost[k].x, y: lost[k].y, vx: away * (20 + k * 16) + (Math.random() - 0.5) * 50, vy: -60, a: lost[k].angle, rest: false, hold: 0.7 });
    });
    this.tilt = this.spin = 0;
    this.feel("error", 0.9);
    this.say(why === "bug" ? "A bug!" : "Whoops!", this.x, this.floor - 90, "#ffb3b3");
    this.on[why]?.(this);
  }

  deliver() {
    for (const f of this.folders) {
      if (Math.abs(f.x - this.x) > 20 || !this.pile.some((p) => p.kind === f.kind)) continue;
      const spots = this.pile.map((p, i) => ({ p, ...this.spot(i) })).filter((s) => s.p.kind === f.kind);
      this.pile = this.pile.filter((p) => p.kind !== f.kind);
      spots.forEach((s, i) => this.flying.push({ kind: f.kind, x: s.x, y: s.y, from: s, folder: f, p: -i * 0.18 }));
      // Each extra item in one visit is worth more, so waiting pays and risks the pile.
      const n = spots.length, points = (10 * n * (n + 1)) / 2;
      this.score += points;
      this.tidied += n;
      this.best = Math.max(this.best, n);
      this.say(`+${points}`, f.x, this.folderY - 26, KINDS[f.kind].light);
      this.feel("success", 0.7);
      this.on.tidy?.(this, n);
    }
  }

  fly(dt) {
    this.flying = this.flying.filter((i) => {
      i.p += dt * 3.2;
      const p = clamp(i.p, 0, 1);
      i.x = i.from.x + (i.folder.x - i.from.x) * p;
      i.y = i.from.y + (this.folderY - i.from.y) * p - Math.sin(p * Math.PI) * 26;
      if (p === 1) i.folder.pulse = 1;
      return p < 1;
    });
    for (const f of this.folders) f.pulse = Math.max(0, f.pulse - dt * 5);
    for (const p of this.pile) p.pop = Math.max(0, p.pop - dt * 6);
    this.notes = this.notes.filter((n) => (n.life -= dt) > 0);
  }

  say(text, x, y, color) { this.notes.push({ text, x: clamp(x, 30, this.w - 30), y, color, life: 1 }); }
  feel(mood, seconds) { this.mood = mood; this.moodLeft = seconds; }

  /** Plays behind the title screen: gather a few, then visit a folder. */
  autopilot() {
    if (this.pile.length < 4) this.goal = null;
    const loose = this.items.filter((i) => KINDS[i.kind] && i.y > this.h * 0.35).sort((a, b) => Math.abs(a.x - this.x) - Math.abs(b.x - this.x))[0];
    if (this.pile.length >= 4 || (!loose && this.pile.length)) this.goal = this.folders.find((f) => f.kind === this.pile[0].kind).x;
    const to = this.goal ?? loose?.x ?? this.w / 2;
    this.input = { dir: 0, target: this.x + clamp(to - this.x, -26, 26) };
  }

  draw(ctx, time) {
    ctx.drawImage(this.sky, 0, 0);
    drawSun(ctx, this.full, this.floor, 1 - this.left / TUNE.round);
    ctx.drawImage(this.ground, 0, 0);
    ctx.save();
    ctx.translate(this.pad, 0);
    for (const f of this.folders) drawFolder(ctx, f.kind, f.x, this.folderY, f.pulse, this.pile.some((p) => p.kind === f.kind), this.floor);
    for (const i of this.items) if (i.rest) drawItem(ctx, i.kind, i.x, i.y);
    ctx.fillStyle = "rgba(0, 0, 0, 0.45)";
    ctx.fillRect(Math.round(this.x) - 20, this.floor - 1, 40, 3);
    const lift = drawOppy(ctx, this.x - WIDTH / 2, this.floor - HEIGHT + 1, { mood: this.mood, t: time, roll: this.roll, look: clamp(this.v / 120, -1, 1) });
    this.pile.forEach((p, i) => {
      const s = this.spot(i);
      drawItem(ctx, p.kind, s.x, s.y - lift - p.pop * 4, s.angle);
    });
    if (this.magnet) {
      const s = this.spot(this.pile.length);
      ctx.strokeStyle = "#ffe891";
      ctx.globalAlpha = 0.5 * Math.min(1, this.magnet);
      for (const k of [0, 0.5]) {
        ctx.beginPath();
        ctx.arc(s.x, s.y, TUNE.magnetReach * (1 - ((time * 0.8 + k) % 1)), 0, Math.PI * 2);
        ctx.stroke();
      }
      ctx.globalAlpha = 1;
    }
    for (const i of this.items) if (!i.rest) drawItem(ctx, i.kind, i.x, i.y, i.a);
    for (const i of this.flying) drawItem(ctx, i.kind, i.x, i.y);
    ctx.textAlign = "center";
    ctx.font = "600 15px Rubik, system-ui, sans-serif";
    ctx.lineWidth = 4;
    ctx.lineJoin = "round";
    for (const n of this.notes) {
      ctx.globalAlpha = Math.min(1, n.life * 2);
      ctx.strokeStyle = "#1e1c24";
      ctx.strokeText(n.text, n.x, n.y - (1 - n.life) * 18);
      ctx.fillStyle = n.color;
      ctx.fillText(n.text, n.x, n.y - (1 - n.life) * 18);
    }
    ctx.restore();
  }
}
