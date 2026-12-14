<script>
  import { onMount } from 'svelte';
  import '../../flower.js';

  export let paused;
  export let launching;
  export let hidden;
  let canvas;
  let time = -7;
  let sway = 0;
  let pointer;
  let draw;
  let raf;
  let last = 0;
  let running = false;

  function frame(now) {
    const dt = last ? Math.min(.08,(now-last)/1000) : 0;
    time += dt;
    sway += dt;
    last = now;
    // Hold the home pose longer than the animation study.
    if (time >= 10) time -= 20;
    if (pointer) {
      pointer.strength += (Number(pointer.active) - pointer.strength)*.16;
      if (!pointer.active && pointer.strength < .01) pointer = null;
    }
    draw(Math.max(time,0), pointer, sway);
    raf = requestAnimationFrame(frame);
  }

  function animate(active) {
    if (running === active) return;
    running = active;
    last = 0;
    cancelAnimationFrame(raf);
    if (active) raf = requestAnimationFrame(frame);
  }

  function burst() {
    if (paused || hidden) return;
    if (time > 3.85 && time < 7.75) return;
    pointer = null;
    time = 3.85;
  }
  $: if (draw) animate(!paused && !hidden);
  $: if (launching) burst();

  onMount(() => {
    const poppy = window.createPoppy(canvas);
    draw = poppy.draw;
    const observer = new ResizeObserver(() => {
      const stacked = getComputedStyle(canvas).getPropertyValue('--stacked').trim() === '1';
      poppy.resize(stacked ? Infinity : canvas.clientWidth * .34);
      draw(Math.max(time,0), pointer, sway);
    });
    observer.observe(canvas);
    return () => {
      observer.disconnect();
      cancelAnimationFrame(raf);
    };
  });
</script>

<button class="flower" aria-label="Burst the poppy" disabled={paused || launching} on:click={burst}
  on:pointermove={e => {
    if (e.pointerType === 'mouse') pointer = {x:e.offsetX,y:e.offsetY,strength:pointer?.strength || 0,active:true};
  }}
  on:pointerleave={() => { if (pointer) pointer.active = false; }}>
  <canvas bind:this={canvas}></canvas>
</button>

<style>
  .flower, canvas { display: block; width:100%; height:100%; }
  .flower:not(:disabled) { cursor: crosshair; }
</style>
