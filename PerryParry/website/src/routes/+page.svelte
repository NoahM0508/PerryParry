<script>
  import { base } from '$app/paths';
  import { onMount, tick } from 'svelte';
  import { Play, Pause, Volume2, VolumeX, Maximize, Minimize, ArrowUpRight } from 'lucide-svelte';
  import Word from '$lib/Word.svelte';
  import Flower from '$lib/Flower.svelte';
  import Info from '$lib/Info.svelte';
  import Game from '$lib/Game.svelte';
  import Feedback from '$lib/Feedback.svelte';
  import theme from '../../../assets/audio/music/Backgroundmusic.mp3';
  import perry from '../../../assets/Perry/1 Pink_Monster/Pink_Monster_Idle_4.png';
  import './site.css';

  let offline = '';
  async function prepareOffline() {
    offline = 'Preparing offline play…';
    try {
      const scope = base + '/';
      const existing = await navigator.serviceWorker.getRegistration(scope);
      const installed = existing?.active?.scriptURL === location.origin + scope + 'sw.js';
      const registration = installed ? existing :
        await navigator.serviceWorker.register(scope + 'sw.js', { updateViaCache: 'none' });
      function refresh() {
        const worker = registration.installing;
        if (worker) {
          worker.onstatechange = refresh;
          if (worker.state !== 'redundant') {
            offline = registration.active ? 'Downloading update…' : 'Preparing offline play…';
            return;
          }
        }
        if (registration.waiting) offline = 'Update ready · Close all game windows to apply';
        else offline = registration.active ? 'Ready offline' : 'Offline download failed · Reload to retry';
      }
      registration.onupdatefound = refresh;
      refresh();
      // A network check must never delay readiness on an offline launch.
      if (installed && navigator.onLine) registration.update().catch(() => {});
    } catch {
      offline = 'Offline setup unavailable';
    }
  }

  let page = '';
  let playing = false;
  let launching = false;
  let sound = false;
  let paused = false;
  let visible = true;
  let fullscreen = false;
  let canExpand = false;
  let music;
  let start;
  let launchTimer;
  let soundError = false;
  let reporting = false;

  onMount(() => {
    if (base === '/PerryParry' && 'serviceWorker' in navigator) prepareOffline();
    const reduced = matchMedia('(prefers-reduced-motion: reduce)');
    paused = reduced.matches;
    canExpand = document.fullscreenEnabled;
    const motion = () => paused = reduced.matches;
    const visibility = () => visible = !document.hidden;
    const expand = () => fullscreen = Boolean(document.fullscreenElement);
    document.addEventListener('fullscreenchange', expand);
    document.addEventListener('visibilitychange', visibility);
    reduced.addEventListener('change', motion);
    music.volume = .32;
    return () => {
      clearTimeout(launchTimer);
      document.removeEventListener('fullscreenchange', expand);
      document.removeEventListener('visibilitychange', visibility);
      reduced.removeEventListener('change', motion);
    };
  });

  async function audio(enable) {
    soundError = false;
    if (enable) {
      try { await music.play(); }
      catch { soundError = true; }
    } else music.pause();
  }

  function launch() {
    if (launching) return;
    launching = true;
    launchTimer = setTimeout(() => {
      music.pause();
      playing = true;
      launching = false;
    }, paused ? 0 : 670);
  }
  async function leave() {
    if (document.fullscreenElement) await document.exitFullscreen();
    playing = false;
    if (sound) audio(true);
    await tick();
    start.focus();
  }
  function expand() {
    if (document.fullscreenElement) document.exitFullscreen();
    else document.documentElement.requestFullscreen();
  }
</script>

<svelte:head>
  {#if base}
    <link rel="manifest" href={base + '/manifest.webmanifest'}/>
    <link rel="apple-touch-icon" href={base + '/perry-180.png'}/>
    <meta name="apple-mobile-web-app-capable" content="yes"/>
    <meta name="apple-mobile-web-app-status-bar-style" content="black-translucent"/>
  {/if}
  <title>Perry Parry</title>
  <link rel="icon" href="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'%3E%3Crect width='32' height='32' fill='%23080808'/%3E%3Ctext x='4' y='32' font-size='39' font-family='monospace' fill='%23f22'%3E*%3C/text%3E%3C/svg%3E"/>
  <meta name="description" content="A dungeon roguelite. Parry your way through the Catacombs, Hollow Keep, and Inferno."/>
</svelte:head>
<audio bind:this={music} src={theme} preload="none" loop></audio>

{#if playing}
  <Game {leave}/>
{:else}
  <div class="title" class:launching>
    <header>
      <div class="brand"><span style:background-image={'url('+perry+')'}></span>PERRY PARRY</div>
      <nav aria-label="Game information">
        <button on:click={() => page = 'About'}>[ About ]</button>
        <button on:click={() => page = 'Controls'}>[ Controls ]</button>
        <button class="sound" title="Toggle title music" aria-pressed={sound} aria-label="Title music"
          on:click={() => { sound = !sound; audio(sound); }}>
          {#if sound && !soundError}<Volume2 size={17}/>{:else}<VolumeX size={17}/>{/if}
          <span>{soundError ? 'Retry' : sound ? 'Audio on' : 'Audio off'}</span>
        </button>
      </nav>
    </header>
    <main>
      <i>+</i><i>+</i><i>+</i><i>+</i>
      <div class="scene">
        <h1><span class="sr-only">Perry Parry</span><Word word="PERRY"/><Word word="PARRY"/></h1>
        <div class="pot">
          <Flower {paused} {launching} hidden={!visible || Boolean(page) || reporting}/>
        </div>
      </div>
      <button class="start" bind:this={start} on:click={launch} disabled={launching}>
        <Play fill="currentColor" size={17}/> PLAY GAME
      </button>
      {#if offline}<small role="status">{offline}</small>{/if}
    </main>
    <footer>
      <button class="notes" on:click={() => page = 'Changelog'}>v0.5 <span>/</span> Changelog <ArrowUpRight size={14}/></button>
      <Feedback openReport={() => { reporting = true; return 'Title screen'; }} closeReport={() => reporting = false}/>
      <div class="tools">
        <button class="icon" aria-label={paused ? 'Play animation' : 'Pause animation'} title={paused ? 'Play animation' : 'Pause animation'} on:click={() => paused = !paused}>
          {#if paused}<Play size={15} fill="currentColor"/>{:else}<Pause size={15} fill="currentColor"/>{/if}
        </button>
        {#if canExpand}
          <button class="icon" on:click={expand} title="Toggle fullscreen" aria-label="Toggle fullscreen">
            {#if fullscreen}<Minimize size={17}/>{:else}<Maximize size={17}/>{/if}
          </button>
        {/if}
      </div>
    </footer>
  </div>
  {#if page}<Info {page} close={() => page = ''}/>{/if}
{/if}
