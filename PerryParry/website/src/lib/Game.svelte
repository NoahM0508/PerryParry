<script>
  import { onMount } from 'svelte';
  import { ArrowLeft, Maximize, Minimize } from 'lucide-svelte';
  import { base } from '$app/paths';
  import Feedback from './Feedback.svelte';
  export let leave;
  let game;
  let panel;
  let fullscreen = false;
  let confirmExit;
  let failure = '';
  let loaded = false;
  let progress = 0;
  let reporting = false;
  let src;
  const url = base + '/game/index.html';

  async function toggle() {
    if (document.fullscreenElement === panel) await document.exitFullscreen();
    else await panel.requestFullscreen();
  }

  onMount(() => {
    const controller = new AbortController();
    fetch(url, {method:'HEAD', signal:controller.signal}).then(res => {
      if (!res.ok) throw new Error();
      src = url;
    }).catch(() => failure = 'Web build unavailable. Check the game export and try again.');
    const change = () => {
      fullscreen = document.fullscreenElement === panel;
      focusGame();
    };
    document.addEventListener('fullscreenchange', change);
    return () => {
      controller.abort();
      document.removeEventListener('fullscreenchange', change);
    };
  });
  function focusGame() {
    if (!reporting) game?.contentDocument?.querySelector('canvas')?.focus();
  }

  function openReport() {
    reporting = true;
    const detail = { context: loaded ? 'Game menu' : 'Game loading' };
    game?.contentWindow?.dispatchEvent(new CustomEvent('perry-feedback', { detail }));
    return detail.context;
  }

  function closeReport() {
    reporting = false;
    focusGame();
  }

  // Godot's Web template owns the real byte progress and removes #status on startup.
  function watch(node) {
    let observer;
    function connect() {
      const doc = node.contentDocument;
      if (!doc.querySelector('canvas')) {
        failure = 'The game did not load. Check the Web export.';
        return;
      }
      function sync() {
        const notice = doc.querySelector('#status-notice');
        const bar = doc.querySelector('#status-progress');
        if (notice?.textContent) failure = notice.textContent;
        if (bar?.position >= 0) progress = Math.round(bar.position*100);
        if (!doc.querySelector('#status')) {
          loaded = true;
          observer?.disconnect();
          focusGame();
        }
      }
      observer = new MutationObserver(sync);
      observer.observe(doc.body,{ subtree:true,childList:true,attributes:true });
      sync();
    }
    node.addEventListener('load',connect);
    return { destroy() { observer?.disconnect(); node.removeEventListener('load',connect); } };
  }
</script>

<section bind:this={panel} class:fullscreen>
  <header>
    <button on:click={() => loaded ? confirmExit.showModal() : leave()}><ArrowLeft size={17}/> Back</button>
    <strong>PERRY PARRY</strong>
    <div class="tools">
      <Feedback openReport={openReport} closeReport={closeReport}/>
      {#if document.fullscreenEnabled}
        <button class="icon" on:click={toggle} aria-label="Toggle fullscreen" title="Toggle fullscreen">
          {#if fullscreen}<Minimize size={18}/>{:else}<Maximize size={18}/>{/if}
        </button>
      {/if}
    </div>
  </header>
  <div class="screen">
    {#if src}
      <iframe bind:this={game} use:watch {src} title="Perry Parry" allow="autoplay; fullscreen; gamepad"></iframe>
    {/if}
    {#if !loaded}
      <div class="status" role="status">
        {#if failure}
          <p>{failure}</p>
          <button on:click={leave}>[ Return to title ]</button>
        {:else}
          <span>{progress === 100 ? 'Starting' : 'Loading'} / {progress}%</span>
          <progress max="100" value={progress}></progress>
        {/if}
      </div>
    {/if}
  </div>
  <dialog bind:this={confirmExit} on:close={focusGame}>
    <p>Return to the title screen? Your current run will end.</p>
    <button on:click={() => confirmExit.close()}>[ Stay ]</button>
    <button on:click={leave}>[ Leave game ]</button>
  </dialog>
</section>

<style>
  section { width:100%; height:100%; display:grid; grid-template-rows:58px 1fr; align-items:center; background:#080808 }
  header { padding:0 3%; display:grid; grid-template-columns:1fr auto 1fr; align-items:center }
  header button { justify-self:start; display:flex; gap:10px; align-items:center; height:40px }
  .tools { display:flex; align-items:center; gap:16px; justify-self:end; margin:0 }
  @media(max-width:600px) {
    header { grid-template-columns:1fr auto; font-size:13px }
    strong { display:none }
    .tools { gap:6px }
  }
  .screen { height:min(calc(100dvh - 58px),56.25vw); width:min(100%,calc((100dvh - 58px)*16/9)); position:relative; margin:auto }
  .fullscreen { grid-template-rows: 0 1fr }
  .fullscreen header { visibility:hidden }
  .fullscreen .screen { width:100%; height:100% }
  @media (orientation:landscape) and (pointer:coarse) {
    section { grid-template-rows:44px minmax(0,1fr) }
    .screen { width:100%; height:100% }
  }
  iframe,.status { position:absolute; inset:0; width:100%; height:100%; border:none }
  .status { background:#080808; display:grid; place-content:center; justify-items:center; text-align:center; gap:20px }
  progress { accent-color:white; width:min(280px,80vw); height:6px }
  dialog { color:white; background:#111; border:1px solid #555; width:min(390px,90%); padding:25px; line-height:1.6 }
  dialog::backdrop { background:#000c }
  dialog button { padding:10px 10px 10px 0 }
</style>
