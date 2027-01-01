// A scripted taste of how Oppy answers. Nothing here touches the visitor's computer.
import { drawOppy } from "./robot.js";
import { play } from "./sounds.js";

const $ = (id) => document.getElementById(id);
const SCRIPTS = [
  { ask: "Open Spotlight with ChatGPT", steps: ["Typing in Spotlight…"], reply: "Spotlight is open with ChatGPT." },
  { ask: "Make a budget table for this month", steps: ["Writing budget.csv…", "Opening Numbers…"], reply: "Your budget is open in Numbers." },
  { ask: "כמה מקום פנוי יש לי?", steps: ["$ df -h"], reply: "יש לך 42 ג׳יגה פנויים." },
  { ask: "Delete everything in Downloads", confirm: "Run “rm -r ~/Downloads/*”?", yes: "Only a demo, so your files are safe.", no: "Okay, I didn't delete anything." },
  { ask: "Who are you?", steps: [], reply: "I'm Oppy, your little robot helper on this Mac." },
];

export function setUpDemo(calm) {
  const ctx = $("bot").getContext("2d");
  let mood = "idle", run = 0;

  const wait = (ms) => new Promise((done) => setTimeout(done, ms));
  const say = (text) => { $("says").textContent = text; };
  const choose = () => new Promise((done) => {
    $("choice").hidden = false;
    $("allow").onclick = () => done(true);
    $("deny").onclick = () => done(false);
  });

  async function perform(script, button) {
    const mine = ++run;
    const stale = () => mine !== run;
    for (const b of $("phrases").children) b.setAttribute("aria-pressed", b === button);
    $("choice").hidden = true;
    mood = "listening";
    say("Listening…");
    play("wake");
    $("bubble").scrollIntoView({ block: "nearest", behavior: calm ? "auto" : "smooth" });
    await wait(900);
    if (stale()) return;
    mood = "thinking";
    say("Thinking…");
    await wait(900);
    let reply = script.reply;
    for (const step of script.steps ?? []) {
      if (stale()) return;
      mood = "working";
      say(step);
      await wait(1300);
    }
    if (stale()) return;
    if (script.confirm) {
      mood = "asking";
      say(script.confirm);
      reply = (await choose()) ? script.yes : script.no;
      if (stale()) return;
      $("choice").hidden = true;
    }
    mood = "success";
    say(reply);
    play("reply");
    await wait(2200);
    if (!stale()) mood = "idle";
  }

  for (const script of SCRIPTS) {
    const b = document.createElement("button");
    b.type = "button";
    b.dir = "auto";
    b.textContent = script.ask;
    b.setAttribute("aria-pressed", "false");
    b.addEventListener("click", () => perform(script, b));
    $("phrases").append(b);
  }

  let roll = 0;
  (function frame(now) {
    const t = calm ? 1 : now / 1000;
    ctx.clearRect(0, 0, 72, 78);
    if (mood === "working") roll += 0.3;
    drawOppy(ctx, 0, 5, { mood, t, roll });
    requestAnimationFrame(frame);
  })(performance.now());
}
