// The app's chirps (Sources/Oppy/UI/RobotSounds.swift), played with Web Audio. Each note is [from Hz, to Hz, seconds].
const CUES = {
  wake: [[520, 780, 0.08], [0, 0, 0.03], [880, 1320, 0.11]],
  reply: [[990, 1180, 0.07], [0, 0, 0.03], [780, 820, 0.06], [0, 0, 0.03], [1180, 1560, 0.13]],
  error: [[520, 440, 0.12], [0, 0, 0.03], [390, 240, 0.2]],
  work: [[620, 700, 0.05], [0, 0, 0.03], [760, 700, 0.05]],
};
const KEY = "oppy-sound";
let audio, wave;
let on = read() !== "off";

function read() { try { return localStorage.getItem(KEY); } catch { return null; } }

export const soundOn = () => on;
export function setSound(value) {
  on = value;
  try { localStorage.setItem(KEY, on ? "on" : "off"); } catch { /* private window */ }
}

export function play(cue, pitch = 1, volume = 0.12) { glide(CUES[cue], pitch, volume); }

/** Climbs with the height of the pile, so a tall one sounds risky. */
export function pop(height) { glide([[420 + height * 70, 560 + height * 90, 0.06]], 1, 0.09); }

function glide(notes, pitch, volume) {
  if (!on) return;
  audio ??= new AudioContext();
  // Odd harmonics give a soft, hollow robot tone.
  wave ??= audio.createPeriodicWave(new Float32Array(6), new Float32Array([0, 1, 0, 0.2, 0, 0.083]));
  if (audio.state === "suspended") audio.resume();
  let at = audio.currentTime;
  for (const [from, to, seconds] of notes) {
    if (from) {
      const osc = audio.createOscillator(), gain = audio.createGain();
      osc.setPeriodicWave(wave);
      osc.frequency.setValueAtTime(from * pitch, at);
      osc.frequency.linearRampToValueAtTime(to * pitch, at + seconds);
      gain.gain.setValueAtTime(0, at);
      gain.gain.linearRampToValueAtTime(volume, at + seconds / 2);
      gain.gain.linearRampToValueAtTime(0, at + seconds);
      osc.connect(gain).connect(audio.destination);
      osc.start(at);
      osc.stop(at + seconds);
    }
    at += seconds;
  }
}
