import { drawOppy } from "./robot.js";
import { setUpGame } from "./play.js";

const icon = Object.assign(document.createElement("canvas"), { width: 72, height: 74 });
drawOppy(icon.getContext("2d"), 0, 4, { t: 1 });
document.querySelector("link[rel=icon]").href = icon.toDataURL();

const copy = document.getElementById("copy"), label = copy.textContent;
copy.addEventListener("click", async () => {
  const command = document.getElementById("brew");
  try {
    await navigator.clipboard.writeText(command.textContent);
    copy.textContent = "Copied, paste in Terminal";
  } catch {
    getSelection().selectAllChildren(command);
    copy.textContent = "Press ⌘C to copy";
  }
  setTimeout(() => { copy.textContent = label; }, 2500);
});

setUpGame(matchMedia("(prefers-reduced-motion: reduce)").matches);
