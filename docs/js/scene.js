// Everything around Oppy: the files, the folders and a blue Martian sunset.
export const ITEM = 16;
export const KINDS = {
  document: { label: "Documents", color: "#5fb4e0", dark: "#2f7ba6", light: "#a9dcf5" },
  picture: { label: "Pictures", color: "#5fcf95", dark: "#2c8a5c", light: "#b4f2cf" },
  song: { label: "Music", color: "#ff9a4a", dark: "#b9561a", light: "#ffd0a0" },
};
const INK = "#1e1c24";

function sprite(w, h, rects) {
  const c = document.createElement("canvas");
  c.width = w;
  c.height = h;
  const ctx = c.getContext("2d");
  for (const [color, ...boxes] of rects) {
    ctx.fillStyle = color;
    for (const box of boxes) ctx.fillRect(...box);
  }
  return c;
}

const SPRITES = {
  document: sprite(16, 16, [
    [INK, [2, 0, 9, 16], [11, 1, 1, 15], [12, 2, 1, 14], [13, 3, 1, 13]],
    ["#f4f8fb", [3, 1, 7, 14], [10, 5, 3, 10]], ["#a9dcf5", [10, 2, 1, 2], [10, 4, 3, 1], [11, 3, 1, 1]],
    ["#5fb4e0", [5, 4, 4, 1], [5, 7, 6, 1], [5, 9, 6, 1], [5, 11, 4, 1]]]),
  picture: sprite(16, 16, [
    [INK, [0, 1, 16, 14]], ["#f4f8fb", [1, 2, 14, 12]], ["#a9dcf5", [3, 4, 10, 8]], ["#ffe891", [10, 5, 2, 2]],
    ["#5fcf95", [3, 9, 10, 3], [5, 7, 2, 2], [4, 8, 4, 1]], ["#2c8a5c", [8, 9, 5, 3], [9, 8, 2, 1]]]),
  song: sprite(16, 16, [
    [INK, [1, 0, 14, 16], [0, 1, 16, 14]], ["#ff9a4a", [1, 1, 14, 14]], ["#ffd0a0", [1, 1, 14, 1]], ["#b9561a", [1, 14, 14, 1]],
    ["#ffffff", [6, 3, 6, 2], [6, 5, 1, 6], [11, 5, 1, 5], [4, 10, 3, 3], [9, 9, 3, 3]]]),
  bug: sprite(16, 16, [
    [INK, [0, 4, 2, 1], [1, 5, 2, 1], [0, 8, 2, 1], [0, 12, 2, 1], [1, 11, 2, 1], [14, 4, 2, 1], [13, 5, 2, 1], [14, 8, 2, 1],
      [14, 12, 2, 1], [13, 11, 2, 1], [4, 0, 1, 2], [11, 0, 1, 2], [5, 1, 6, 1], [4, 2, 8, 3], [3, 4, 10, 9], [5, 13, 6, 1]],
    ["#ff7a7a", [4, 5, 8, 7], [5, 12, 6, 1]], ["#a8323a", [7, 5, 2, 8]], ["#ffffff", [5, 3, 2, 1], [9, 3, 2, 1]]]),
  magnet: sprite(16, 16, [
    [INK, [1, 1, 6, 11], [9, 1, 6, 11], [2, 10, 12, 4], [4, 14, 8, 1]], ["#ff7a7a", [2, 5, 4, 6], [10, 5, 4, 6], [3, 10, 10, 3], [5, 13, 6, 1]],
    [INK, [7, 5, 2, 4]], ["#e6e9ed", [2, 2, 4, 3], [10, 2, 4, 3]]]),
};

export function drawItem(ctx, kind, x, y, angle = 0) {
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(angle);
  ctx.drawImage(SPRITES[kind], -ITEM / 2, -ITEM / 2);
  ctx.restore();
}

export function drawFolder(ctx, kind, x, y, pulse, wanted, floor) {
  const k = KINDS[kind], grow = 1 + pulse * 0.18;
  if (wanted) {
    const beam = ctx.createLinearGradient(0, y, 0, floor);
    beam.addColorStop(0, k.color + "66");
    beam.addColorStop(1, k.color + "14");
    ctx.fillStyle = beam;
    ctx.beginPath();
    ctx.moveTo(x - 18, y);
    ctx.lineTo(x + 18, y);
    ctx.lineTo(x + 30, floor);
    ctx.lineTo(x - 30, floor);
    ctx.fill();
  }
  ctx.save();
  ctx.translate(x, y);
  ctx.scale(grow, grow);
  const rect = (rx, ry, w, h, c) => { ctx.fillStyle = c; ctx.fillRect(rx, ry, w, h); };
  rect(-22, -17, 19, 6, INK);
  rect(-23, -13, 46, 30, INK);
  rect(-21, -16, 17, 5, k.dark);
  rect(-22, -12, 44, 28, k.dark);
  rect(-22, -7, 44, 23, k.color);
  rect(-22, -7, 44, 1, k.light);
  ctx.drawImage(SPRITES[kind], -8, -4);
  ctx.restore();
  ctx.fillStyle = "#fff";
  ctx.font = "500 10px Rubik, system-ui, sans-serif";
  ctx.textAlign = "center";
  ctx.fillText(k.label, x, y + 30);
}

// Sunsets on Mars are blue around the sun. The top matches the page's night color.
const SKY = ["#070708", "#08090b", "#0a0d10", "#0e1319", "#141c25", "#1c2833", "#273846", "#365063", "#4c7088", "#6c9cb4"];

export function drawSky(ctx, w, floor) {
  // Most of the window stays dark; the glow gathers near the ground.
  const glow = Math.min(floor * 0.72, 250), band = glow / (SKY.length - 1);
  ctx.fillStyle = SKY[0];
  ctx.fillRect(0, 0, w, floor);
  SKY.slice(1).forEach((c, i) => {
    const y = Math.floor(floor - glow + i * band);
    ctx.fillStyle = c;
    ctx.fillRect(0, y, w, Math.ceil(band) + 1);
    for (let x = i % 2; x < w; x += 2) ctx.fillRect(x, y - 1, 1, 1);
    for (let x = i % 4; x < w; x += 4) ctx.fillRect(x, y - 3, 1, 1);
  });
  for (let i = 0; i < w / 14; i++) {
    // A cheap hash scatters the stars the same way every time.
    const r = (k) => Math.abs(Math.sin(i * k + k) * 43758.5) % 1;
    ctx.fillStyle = r(3.7) > 0.7 ? "#d9f3ff" : "#5b6570";
    ctx.fillRect(Math.floor(r(12.99) * w), Math.floor(r(78.23) * floor * 0.6), 1, 1);
  }
}

/** `down` runs from 0 to 1 as the round ends. */
export function drawSun(ctx, w, floor, down) {
  const sun = Math.round(w * 0.67), at = Math.round(floor - 82 + down * 84);
  for (const [r, c] of [[15, "#a9d3df"], [10, "#d9f3ff"], [7, "#ffffff"]]) {
    for (let y = -r; y <= r; y++) {
      const half = Math.round(Math.sqrt(r * r - y * y));
      ctx.fillStyle = c;
      ctx.fillRect(sun - half, at + y, half * 2, 1);
    }
  }
}

export function drawGround(ctx, w, h, floor) {
  const dune = (base, size, speed, color, phase) => {
    ctx.fillStyle = color;
    for (let x = 0; x < w; x++) {
      const y = Math.round(base - Math.sin(x * speed + phase) * size - Math.sin(x * speed * 2.3 + phase) * size * 0.4);
      ctx.fillRect(x, y, 1, h - y);
    }
  };
  dune(floor - 22, 9, 0.013, "#33323e", 1);
  dune(floor - 9, 6, 0.021, "#211e26", 3);
  ctx.fillStyle = "#100f11";
  ctx.fillRect(0, floor - 2, w, h - floor + 2);
  ctx.fillStyle = "#8a5a3c";
  ctx.fillRect(0, floor - 2, w, 1);
  ctx.fillStyle = "#1b1819";
  for (let i = 0; i < w / 7; i++) ctx.fillRect((i * 53.7) % w, floor + 4 + ((i * 7.3) % (h - floor - 4)), 3, 1);
}
