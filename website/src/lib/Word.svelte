<script>
  import { onMount } from 'svelte';

  export let word;
  let canvas;

  // Bit rows of an original condensed alphabet, expanded to a typewriter grid.
  const font = {
    P: [62,63,51,51,63,62,48,48,48],
    E: [63,63,48,48,62,48,48,63,63],
    R: [62,63,51,51,62,60,54,51,51],
    Y: [51,51,51,51,30,12,12,12,12],
    A: [30,63,51,51,51,63,63,51,51]
  };

  onMount(() => {
    const ctx = canvas.getContext('2d');
    const ink = '##@@%#8#@$%#@';
    function paint() {
      const block = canvas.clientWidth < 300 ? 2 : 3;
      const gap = block;
      const width = word.length * (6 * block + gap) - gap;
      const rows = 9 * block;
      const ratio = Math.max(2, devicePixelRatio);
      canvas.width = canvas.clientWidth * ratio;
      canvas.height = canvas.clientHeight * ratio;
      const dx = canvas.width / (width + 2), dy = canvas.height / (rows+2);
      ctx.textBaseline = 'middle';
      ctx.textAlign = 'center';
      ctx.scale(dx / 10, dy / 14);
      ctx.font = 'bold 17px "Courier New", monospace';
      for (let z = 2; z >= 0; z--) {
        ctx.fillStyle = z ? '#777' : '#f1f1ee';
        [...word].forEach((char,i) => {
          for (let y=0; y<rows; y++) {
            for (let x=0; x<block*6; x++) {
              if (!(font[char][Math.floor(y/block)] & (32 >> Math.floor(x/block)))) continue;
              const n = (x*13 + y*71 + (x*y*31)%73 + i*47);
              const glyph = z ? (z === 2 ? ':' : '/') : ink[n % ink.length];
              ctx.fillText(glyph, (i*(block*6+gap)+x+z+.5)*10, (y+z*.6+.5)*14);
            }
          }
        });
      }
    }
    const observer = new ResizeObserver(paint);
    observer.observe(canvas);
    paint();
    return () => observer.disconnect();
  });
</script>

<canvas bind:this={canvas} aria-hidden="true"></canvas>

<style>
  canvas { display: block; width: 100%; aspect-ratio: 3.12; }
</style>
