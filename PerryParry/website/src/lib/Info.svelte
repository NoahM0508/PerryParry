<script>
  import { onMount } from 'svelte';
  import { X } from 'lucide-svelte';

  export let page;
  export let close;
  let dialog;
  let device = 'Keyboard + mouse';
  const devices = ['Keyboard + mouse', 'Controller', 'Touch'];
  const controls = [
    ['Move', 'W A S D', 'Left stick'],
    ['Aim', 'Mouse', 'Right stick'],
    ['Shoot', 'Left click', 'RB'],
    ['Parry', 'Space', 'LB'],
    ['Dash', 'Shift', 'B'],
    ['Reload', 'R', 'X'],
    ['Swap weapon', 'C', 'Y'],
    ['Pick up', 'E', 'D-pad up'],
    ['Drop', 'Q', 'D-pad down'],
    ['Map', 'M', 'View'],
    ['Pause', 'P', 'Start'],
    ['Confirm', 'Enter', 'A']
  ];
  onMount(() => {
    if (matchMedia('(pointer: coarse)').matches) device = 'Touch';
    dialog.showModal();
  });
</script>

<dialog bind:this={dialog} on:close={close} aria-labelledby="heading">
  <div class="heading">
    <h2 id="heading">{page}</h2>
    <button class="icon" on:click={() => dialog.close()} aria-label="Close" title="Close"><X size={20}/></button>
  </div>
  {#if page === 'Controls'}
    <div class="devices">
      {#each devices as name}
        <button aria-pressed={device === name} on:click={() => device = name}>{name}</button>
      {/each}
    </div>
    {#if device === 'Touch'}
      <h3>Move and fight</h3>
      <p>Drag in the lower left to move. Lift your thumb to reset the stick. Perry fires automatically. Hold the playfield on the right to aim manually.</p>
      <p>Tap Parry to guard in the direction you’re moving. Stand still to face the nearest visible enemy.</p>
      <h3>Weapons</h3>
      <p>Tap a nearby weapon to pick it up. Tap a weapon slot to equip it. Hold until the gold bar fills to drop it, or slide off to cancel.</p>
      <h3>HUD</h3>
      <p>Tap the XP panel to expand or collapse it. Use appears near doors, shops and shrines when you can interact.</p>
    {:else}
      <dl>
        {#each controls as row}
          <dt>{row[0]}</dt><dd>{row[device === 'Controller' ? 2 : 1]}</dd>
        {/each}
      </dl>
    {/if}
  {:else if page === 'About'}
    <h3>Perry Parry</h3>
    <p>A dungeon roguelite about sending attacks back where they came from. Aim into a volley, parry it, and chain the next catch while your combo is still alive.</p>
    <p>Choose Perry, Guardian, or Runner. Find two seals on each floor to reach its boss. Defeat the Demon and see how long you can survive in overtime.</p>
    <dl>
      <dt>Game design &amp; code</dt><dd>SkylanderUnknown</dd>
      <dt>Engine</dt><dd>Godot 4.8</dd>
    </dl>
  {:else}
    <h3>v0.5 / The Descent</h3>
    <p>Three dungeons now form a single run. Your build, health, and coins carry through each descent.</p>
    <h3>01 / Catacombs</h3>
    <p>Clear two arenas and face the Ooze in its first encounter.</p>
    <h3>02 / Hollow Keep</h3>
    <p>Imps join the hunt. Arena guardians stand between you and the Mage.</p>
    <h3>03 / Inferno</h3>
    <p>Only demons remain. Survive the guardians and defeat the Demon to unlock overtime.</p>
  {/if}
</dialog>

<style>
  dialog { background:#0c0c0c; color:inherit; border:1px solid #555; width:min(520px,92%); padding:24px 30px 32px; max-height:90dvh }
  dialog::backdrop { background:#040404df }
  .heading, .devices { display:flex; align-items:center; justify-content:space-between; border-bottom:1px solid #444; padding-bottom:12px }
  h2 { font-size:22px; margin:0; text-transform:uppercase }
  h3 { font-size:16px; margin:24px 0 0 }
  p { line-height:1.6; color:#bbb; margin:.6em 0 0 }
  .devices { padding:12px 0; color:#888; gap:8px }
  .devices button { padding:6px 0 }
  .devices [aria-pressed=true] { color:#fff; text-decoration:underline; text-underline-offset:5px }
  dl { display:grid; grid-template-columns:1fr auto; margin:18px 0 0; gap:13px 0 }
  dt { color:#aaa }
  dd { text-align:right; margin:0 }
  @media(max-width: 440px) { dialog { padding:14px 16px 24px; font-size:13px } }
</style>
