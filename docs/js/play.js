// Connects the game to the page: size, input, score and words.
import { Game } from "./game.js";
import { play, pop } from "./sounds.js";

const $ = (id) => document.getElementById(id);
const BEST = "oppy-best";
const STEP = 1 / 120;
// Keys still moving when a round ends should not start the next one.
const REST = 800;
const AGAIN = matchMedia("(pointer: coarse)").matches ? "Tap the screen" : "Press an arrow key";
const SIDE = { ArrowLeft: "left", KeyA: "left", ArrowRight: "right", KeyD: "right" };
const FIELD = { wide: 600, narrow: 300, tall: 400, low: 230, phone: 620 };

export function setUpGame(calm) {
  const canvas = $("game"), ctx = canvas.getContext("2d"), page = document.body;
  const held = { left: new Set(), right: new Set() };
  let state = "title", endedAt = -REST, last = 0, spare = 0, scale = 1, best = load();

  const live = () => state === "playing";
  const game = new Game({
    catch: (g) => live() && pop(g.pile.length),
    tidy: (_, n) => live() && play("reply", 1 + n * 0.04),
    topple: () => live() && play("error"),
    bug: () => live() && play("error", 1.3),
    magnet: () => live() && play("wake"),
    end,
  });

  function load() { try { return Number(localStorage.getItem(BEST)) || 0; } catch { return 0; } }

  // The scenery fills the screen; the game itself keeps a fair width in the middle.
  function size() {
    const { width: w, height: h } = canvas.getBoundingClientRect();
    if (!w || !h) return;
    const deck = parseFloat(getComputedStyle(document.documentElement).getPropertyValue("--deck"));
    // On a small screen the folders still need to fit above the ground.
    scale = w < FIELD.phone ? Math.min(w / FIELD.narrow, (h - deck) / FIELD.low) : Math.min(w / 560, h / FIELD.tall);
    const full = Math.ceil(w / scale), tall = Math.ceil(h / scale);
    const k = Math.max(1, Math.round(scale * devicePixelRatio));
    canvas.width = full * k;
    canvas.height = tall * k;
    ctx.setTransform(k, 0, 0, k, 0, 0);
    ctx.imageSmoothingEnabled = false;
    game.resize(Math.min(full, FIELD.wide), tall, { full, ground: deck / scale });
    game.draw(ctx, last / 1000);
  }

  function setState(next) {
    state = next;
    page.classList.toggle("playing", live());
  }

  function start() {
    if (live()) return true;
    if (performance.now() - endedAt < REST) return false;
    if (state !== "paused") game.reset();
    release();
    setState("playing");
    play("wake");
    $("live").textContent = "Playing. Arrow keys drive Oppy, Escape pauses.";
    return true;
  }

  function pause() {
    if (!live()) return;
    setState("paused");
    say("Paused.", "Oppy is holding very still.", "to keep going");
  }

  function end() {
    const record = game.score > best;
    best = Math.max(best, game.score);
    try { localStorage.setItem(BEST, best); } catch { /* private window */ }
    setState("over");
    endedAt = performance.now();
    const files = `${game.tidied} ${game.tidied === 1 ? "file" : "files"} put away, ${game.messy} left out.`;
    say(`${game.score} points.`, record ? `${files} That's your best yet.` : files, "to play again");
    play(game.tidied ? "reply" : "error");
    panel();
  }

  function say(title, text, next) {
    $("hint").textContent = `${AGAIN} ${next}.`;
    $("title").textContent = title;
    $("text").textContent = text;
    $("live").textContent = `${title} ${text} ${$("hint").textContent}`;
  }

  function panel() { $("score").textContent = game.score; }

  function steer() {
    for (const side of ["left", "right"]) $(side).classList.toggle("down", held[side].size > 0);
    game.input.dir = Number(held.right.size > 0) - Number(held.left.size > 0);
    if (game.input.dir) game.input.target = null;
  }

  function release() {
    held.left.clear();
    held.right.clear();
    game.input = { dir: 0, target: null };
    steer();
  }

  function frame(now) {
    requestAnimationFrame(frame);
    const dt = Math.min(0.05, (now - last) / 1000);
    last = now;
    // The title scene plays by itself unless the visitor prefers less motion.
    if (!live() && (state !== "title" || calm)) return;
    spare += dt;
    while (spare >= STEP) {
      game.update(STEP);
      spare -= STEP;
    }
    game.draw(ctx, now / 1000);
    panel();
  }

  addEventListener("keydown", (e) => {
    if (e.metaKey || e.ctrlKey || e.altKey) return;
    if (e.code === "Escape") pause();
    else if (SIDE[e.code] && (live() || !e.repeat) && start()) {
      e.preventDefault();
      held[SIDE[e.code]].add(e.code);
      steer();
    }
  });
  addEventListener("keyup", (e) => { if (held[SIDE[e.code]]?.delete(e.code)) steer(); });

  for (const side of ["left", "right"]) {
    const key = $(side);
    key.addEventListener("pointerdown", (e) => {
      if (!start()) return;
      key.setPointerCapture(e.pointerId);
      held[side].add("pointer");
      steer();
    });
    for (const done of ["pointerup", "pointercancel", "lostpointercapture"]) {
      key.addEventListener(done, () => { if (held[side].delete("pointer")) steer(); });
    }
  }

  const follow = (e) => { if (live()) game.input.target = (e.clientX - canvas.getBoundingClientRect().left) / scale - game.pad; };
  canvas.addEventListener("pointermove", follow);
  canvas.addEventListener("pointerdown", (e) => { if (start()) follow(e); });
  addEventListener("blur", () => { release(); pause(); });
  document.addEventListener("visibilitychange", () => document.hidden && pause());
  new ResizeObserver(size).observe(canvas);

  $("hint").textContent = `${AGAIN} to start.`;
  setState("title");
  size();
  panel();
  // Canvas labels need the font, which can arrive after the first drawing.
  document.fonts.load("500 10px Rubik").then(() => game.draw(ctx, last / 1000));
  requestAnimationFrame(frame);
}
