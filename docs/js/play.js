// Connects the game to the page: size, input, score panel and the card over the screen.
import { Game } from "./game.js";
import { play, pop, setSound, soundOn } from "./sounds.js";

const $ = (id) => document.getElementById(id);
const BEST = "oppy-best";
const STEP = 1 / 120;
const LEFT = ["ArrowLeft", "KeyA"], RIGHT = ["ArrowRight", "KeyD"];

export function setUpGame(calm) {
  const canvas = $("game"), ctx = canvas.getContext("2d"), screen = $("screen");
  const keys = new Set();
  let state = "title", last = 0, spare = 0, visible = true, best = load();

  const game = new Game({
    catch: (g) => live() && pop(g.pile.length),
    tidy: (_, n) => live() && play("reply", 1 + n * 0.04),
    topple: () => live() && play("error"),
    bug: () => live() && play("error", 1.3),
    magnet: () => live() && play("wake"),
    end,
  });
  const live = () => state === "playing";

  function load() { try { return Number(localStorage.getItem(BEST)) || 0; } catch { return 0; } }

  function size() {
    const box = canvas.getBoundingClientRect();
    if (!box.width) return;
    const w = box.width < 560 ? 300 : 560, h = Math.round((w * box.height) / box.width);
    const k = Math.max(1, Math.round((box.width * devicePixelRatio) / w));
    canvas.width = w * k;
    canvas.height = h * k;
    ctx.setTransform(k, 0, 0, k, 0, 0);
    ctx.imageSmoothingEnabled = false;
    if (w !== game.w || h !== game.h) game.resize(w, h);
    game.draw(ctx, last / 1000);
  }

  function setState(next) {
    state = next;
    document.body.classList.toggle("playing", live());
    $("card").hidden = live();
    $("pause").disabled = !live();
  }

  function start() {
    if (state !== "paused") game.reset();
    game.input = { dir: 0, target: null };
    keys.clear();
    setState("playing");
    play("wake");
    screen.parentElement.scrollIntoView({ block: "nearest", behavior: calm ? "auto" : "smooth" });
    $("live").textContent = "Playing. Arrow keys move Oppy, Escape pauses.";
  }

  function pause() {
    if (!live()) return;
    setState("paused");
    show("Paused", "Oppy is holding everything. Gently.", "Keep tidying");
  }

  function end() {
    const record = game.score > best;
    best = Math.max(best, game.score);
    try { localStorage.setItem(BEST, best); } catch { /* private window */ }
    const mess = game.messy;
    const title = !game.tidied ? "Still a mess" : mess <= 3 ? "Spotless" : mess <= 10 ? "Much better" : "It's a start";
    const biggest = game.best > 1 ? ` Biggest drop: ${game.best} at once.` : "";
    setState("over");
    show(title, `You put away ${game.tidied} ${game.tidied === 1 ? "file" : "files"} for ${game.score} points${record ? ", your best yet" : ""}. ${mess} left out.${biggest}`, "Tidy again");
    play(game.tidied ? "reply" : "error");
    panel();
  }

  function show(title, text, button) {
    $("card-title").textContent = title;
    $("card-text").textContent = text;
    $("start").textContent = button;
    $("live").textContent = `${title}. ${text}`;
    $("start").focus({ preventScroll: true });
  }

  function panel() {
    const left = Math.ceil(state === "title" ? 60 : game.left);
    $("time").textContent = left;
    $("score").textContent = state === "title" ? 0 : game.score;
    $("best").textContent = best;
    $("lamps").classList.toggle("late", left <= 10);
    [...$("lamps").children].forEach((lamp, i) => lamp.classList.toggle("on", left > i * 15));
  }

  function steer() {
    const held = (codes) => codes.some((c) => keys.has(c));
    game.input.dir = Number(held(RIGHT)) - Number(held(LEFT));
    if (game.input.dir) game.input.target = null;
  }

  function frame(now) {
    requestAnimationFrame(frame);
    const dt = Math.min(0.05, (now - last) / 1000);
    last = now;
    if (!visible) return;
    // The title scene plays by itself unless the visitor prefers less motion.
    if (live() || (state === "title" && !calm)) {
      spare += dt;
      while (spare >= STEP) {
        game.update(STEP);
        spare -= STEP;
      }
      game.draw(ctx, now / 1000);
      panel();
    }
  }

  addEventListener("keydown", (e) => {
    if (!live() || e.metaKey || e.ctrlKey || e.altKey) return;
    if (e.code === "Escape" || e.code === "KeyP") return pause();
    if (![...LEFT, ...RIGHT].includes(e.code)) return;
    e.preventDefault();
    keys.add(e.code);
    steer();
  });
  addEventListener("keyup", (e) => { if (keys.delete(e.code)) steer(); });
  const follow = (e) => {
    if (!live()) return;
    const box = canvas.getBoundingClientRect();
    game.input.target = ((e.clientX - box.left) / box.width) * game.w;
  };
  canvas.addEventListener("pointermove", follow);
  canvas.addEventListener("pointerdown", follow);
  addEventListener("blur", pause);
  document.addEventListener("visibilitychange", () => document.hidden && pause());
  $("start").addEventListener("click", start);
  $("pause").addEventListener("click", pause);
  $("sound").addEventListener("click", () => { setSound(!soundOn()); soundLabel(); play("work"); });

  function soundLabel() {
    $("sound").textContent = soundOn() ? "Sound on" : "Sound off";
    $("sound").setAttribute("aria-pressed", soundOn());
  }

  $("how").textContent = matchMedia("(pointer: coarse)").matches ? "Slide your finger to drive." : "Drive with the mouse or the arrow keys.";
  new ResizeObserver(size).observe(canvas);
  new IntersectionObserver(([e]) => { visible = e.isIntersecting; if (!visible) pause(); }).observe(canvas);
  soundLabel();
  panel();
  setState("title");
  requestAnimationFrame(frame);
  return game;
}
