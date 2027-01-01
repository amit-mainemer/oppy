import { drawOppy } from "./robot.js";
import { setUpDemo } from "./demo.js";
import { setUpGame } from "./play.js";

const calm = matchMedia("(prefers-reduced-motion: reduce)").matches;

for (const c of document.querySelectorAll("canvas[data-oppy]")) {
  drawOppy(c.getContext("2d"), 0, 4, { t: 1 });
  document.querySelector("link[rel=icon]").href = c.toDataURL();
}

setUpGame(calm);
setUpDemo(calm);

if (!calm) {
  const turn = () => document.getElementById("roller").style.setProperty("--turn", `${Math.round(scrollY * 0.6)}px`);
  addEventListener("scroll", turn, { passive: true });
  turn();
}

const copy = document.getElementById("copy");
copy.addEventListener("click", async () => {
  try {
    await navigator.clipboard.writeText(document.getElementById("commands").textContent);
    copy.textContent = "Copied";
  } catch {
    getSelection().selectAllChildren(document.getElementById("commands"));
    copy.textContent = "Press ⌘C to copy";
  }
  setTimeout(() => { copy.textContent = "Copy commands"; }, 2000);
});
