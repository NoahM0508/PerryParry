const canvas = document.querySelector('canvas');
const poppy = createPoppy(canvas);
const play = document.querySelector('#play');
const full = document.querySelector('#full');
const burst = document.querySelector('#burst');
const loop = document.querySelector('#loop');
const timeline = document.querySelector('#time');
const clock = document.querySelector('output');
const reduced = matchMedia('(prefers-reduced-motion: reduce)');
let time = 0;
let playing = !reduced.matches;
let looping = true;
let previous = 0;
let request = 0;
let pointer = null;

function label(button, text) {
  button.title = text;
  button.setAttribute('aria-label', text);
}
function render() {
  poppy.draw(time, pointer);
  timeline.value = time;
  timeline.style.setProperty('--at', time*10 + '%');
  clock.value = time.toFixed(2).padStart(5,'0');
  burst.disabled = playing && time >= 4 && time < 8;
}
function tick(now) {
  request = 0;
  if (!playing) return;
  if (previous) time += Math.min(.1, (now - previous)/1000);
  previous = now;
  if (time >= 10) {
    if (!looping) {
      time = 10;
      setPlaying(false);
      return;
    }
    time %= 10;
  }
  if (pointer) {
    pointer.strength += ((pointer.active ? 1 : 0)-pointer.strength)*.16;
    if (!pointer.active && pointer.strength < .01) pointer = null;
  }
  render();
  request = requestAnimationFrame(tick);
}
function setPlaying(next) {
  playing = next;
  if (next && time >= 10) time = 0;
  previous = 0;
  cancelAnimationFrame(request);
  play.classList.toggle('paused',!next);
  label(play, next ? 'Pause' : 'Play');
  render();
  if (playing) request = requestAnimationFrame(tick);
}
function explode() {
  if (burst.disabled) return;
  pointer = null;
  time = 3.78;
  setPlaying(true);
}
burst.onclick = canvas.onclick = explode;
play.onclick = () => setPlaying(!playing);
loop.onclick = () => {
  looping = !looping;
  loop.setAttribute('aria-pressed', String(looping));
};
timeline.oninput = () => {
  time = timeline.valueAsNumber;
  pointer = null;
  setPlaying(false);
};
canvas.onpointermove = event => {
  if (event.pointerType === 'mouse' && playing && !reduced.matches) {
    pointer = { x:event.offsetX, y:event.offsetY, strength:pointer?.strength || 0, active:true };
  }
};
canvas.onpointerleave = () => { if (pointer) pointer.active = false; };
document.addEventListener('keydown', event => {
  if (event.code === 'Space' && event.target === document.body && !event.repeat) {
    event.preventDefault();
    setPlaying(!playing);
  }
});
full.hidden = !document.fullscreenEnabled;
full.onclick = async () => {
  try {
    if (document.fullscreenElement) await document.exitFullscreen();
    else await document.documentElement.requestFullscreen();
  } catch {
    full.hidden = true;
  }
};
document.onfullscreenchange = () => label(full, document.fullscreenElement ? 'Exit fullscreen' : 'Enter fullscreen');
document.onvisibilitychange = () => { previous = 0; };
reduced.onchange = () => { if (reduced.matches) setPlaying(false); };
new ResizeObserver(() => {
  poppy.resize();
  render();
}).observe(canvas);
poppy.resize();
setPlaying(playing);
