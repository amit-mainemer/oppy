// Oppy, ported from Sources/Oppy/UI/RobotSprite.swift and RobotRenderer.swift.
export const WIDTH = 72, HEIGHT = 70;

const INK = "#1e1c24";
const YELLOW = ["#ffe891", "#f7cd4a", "#e9b32c", "#c48a1f", "#8f5f1b"];
const STEEL = ["#e6e9ed", "#bfc5ce", "#8f97a3", "#646c78", "#434954"];
const GLASS = ["#3d4653", "#2a313c", "#1e242d", "#1e242d", "#1e242d"];
const IRON = ["#8b8792", "#67636f", "#4a4753", "#35323d", "#24222b"];
const ORANGE = ["#ffd0a0", "#ff9a4a", "#e8742a", "#e8742a", "#e8742a"];
const LIGHTS = [30, 33, 36, 39];
const ACCENT = { idle: "#d9f3ff", thinking: "#d9f3ff", listening: "#7ff0ff", working: "#7ff0ff", asking: "#ffd36e", success: "#a8ffcb", error: "#ff7a7a" };

// Outlined superellipse, lit from the upper left. Higher n is boxier.
function blob(ctx, cx, cy, rx, ry, ramp, n) {
  const inside = (dx, dy, grow) => (Math.abs(dx) / (rx + grow)) ** n + (Math.abs(dy) / (ry + grow)) ** n <= 1;
  const slope = (v) => Math.abs(v) ** (n - 1) * Math.sign(v);
  for (let y = 0; y < HEIGHT; y++) {
    for (let x = 0; x < WIDTH; x++) {
      const dx = x + 0.5 - cx, dy = y + 0.5 - cy;
      if (inside(dx, dy, 0)) {
        const light = 0.5 * slope(dx / rx) + 0.75 * slope(dy / ry);
        ctx.fillStyle = ramp[[-0.6, -0.25, 0.3, 0.66].filter((v) => light >= v).length];
      } else if (inside(dx, dy, 1.1)) ctx.fillStyle = INK;
      else continue;
      ctx.fillRect(x, y, 1, 1);
    }
  }
}

const body = (() => {
  const c = document.createElement("canvas");
  c.width = WIDTH;
  c.height = HEIGHT;
  const ctx = c.getContext("2d");
  const rect = (x, y, w, h, color) => { ctx.fillStyle = color; ctx.fillRect(x, y, w, h); };
  blob(ctx, 36, 62, 18, 6.5, IRON, 4.5);
  for (const x of [15, 57]) blob(ctx, x, 62, 2.4, 4.5, STEEL, 3);
  for (const x of [9, 63]) {
    blob(ctx, x, 42, 4, 4.6, STEEL, 2.6);
    blob(ctx, x, 51, 2, 5, GLASS, 3);
    blob(ctx, x, 58, 3.6, 3, STEEL, 3);
  }
  blob(ctx, 36, 34, 25, 20, YELLOW, 2.9);
  blob(ctx, 36, 14, 12, 2.6, STEEL, 4);
  blob(ctx, 36, 9.5, 4, 2.2, ORANGE, 4);
  rect(14, 46, 44, 1, YELLOW[4]);
  rect(14, 47, 44, 1, YELLOW[0]);
  for (const x of [15, 56]) rect(x, 43, 1, 1, YELLOW[4]);
  blob(ctx, 36, 53, 20, 1.8, STEEL, 5);
  blob(ctx, 36, 31, 20, 9.8, STEEL, 3.2);
  blob(ctx, 36, 31, 18, 7.9, GLASS, 3.2);
  rect(20, 26, 5, 1, "#5a6675");
  rect(20, 27, 2, 1, "#5a6675");
  rect(29, 49, 14, 2, GLASS[1]);
  return c;
})();

export function bob(mood, t) {
  switch (mood) {
    case "idle": return Math.sin(t * 1.6) + 1;
    case "listening": return 1.5 + Math.sin(t * 9) * 0.5;
    case "thinking": return Math.sin(t * 2.6) + 1;
    case "working": return Math.abs(Math.sin(t * 8));
    case "asking": return 1;
    case "success": return Math.abs(Math.sin(t * 5)) * 3;
    default: return 0;
  }
}

/** Draws Oppy with his top-left corner at x, y. `roll` is the roller's turn in pixels, `look` shifts his eyes. */
export function drawOppy(ctx, x, y, { mood = "idle", t = 0, roll = 0, look = 0 } = {}) {
  const lift = bob(mood, t), color = ACCENT[mood];
  const rect = (rx, ry, w, h, c) => { ctx.fillStyle = c; ctx.fillRect(x + rx, y + ry - lift, w, h); };
  ctx.drawImage(body, x, y - lift);

  const shift = ((Math.round(roll) % 5) + 5) % 5;
  for (let rx = 21 + shift; rx <= 51; rx += 5) rect(rx, 57, 1, 11, IRON[4]);

  LIGHTS.forEach((lx, i) => {
    const on = { idle: i === 0, listening: i <= 1.5 + Math.sin(t * 9) * 2, success: true,
      asking: Math.floor(t * 2.5) % 2 === 0, error: Math.floor(t * 2.5) % 2 === 0 }[mood] ?? Math.floor(t * 6) % 4 === i;
    rect(lx, 49, 2, 2, on ? color : STEEL[3]);
  });

  if (mood !== "idle" && mood !== "success") {
    ctx.globalAlpha = (Math.sin(t * 5) + 1) / 2;
    rect(33, 8, 6, 3, mood === "error" ? "#ff7a7a" : "#ffd9a0");
    ctx.globalAlpha = 1;
  }

  const blink = t % 3.7 < 0.13;
  for (const [cx, side] of [[28, -1], [44, 1]]) {
    const open = (ex, ey, h) => {
      const top = ey - h / 2;
      rect(ex - 2, top, 4, h, color);
      rect(ex - 3, top + 1, 6, h - 2, color);
      const edge = (...a) => rect(...a, color === "#d9f3ff" ? "#5fb4e0" : color);
      ctx.globalAlpha = color === "#d9f3ff" ? 1 : 0.55;
      edge(ex - 4, top + 1, 1, h - 2);
      edge(ex + 3, top + 1, 1, h - 2);
      ctx.globalAlpha = 1;
    };
    if (mood === "success") {
      rect(cx - 2, 28, 4, 2, color);
      rect(cx - 4, 30, 2, 3, color);
      rect(cx + 2, 30, 2, 3, color);
    } else if (mood === "error") {
      for (let i = 0; i < 4; i++) {
        rect(cx + i * 2 - 4, 27 + i * 2, 2, 2, color);
        rect(cx + i * 2 - 4, 33 - i * 2, 2, 2, color);
      }
    } else if (mood === "asking") open(cx, 31 - (side > 0 ? 1 : 0), side > 0 ? 12 : 8);
    else if (mood === "thinking") open(cx + Math.round(Math.sin(t * 2.4) * 3), 30, 8);
    else if (blink) rect(cx - 3, 31, 6, 1, color);
    else open(cx + Math.round(look * 3), 31, mood === "working" ? 8 : 10);
  }
  return lift;
}
