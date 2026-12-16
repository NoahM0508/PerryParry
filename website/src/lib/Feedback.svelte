<script>
  import { ArrowUpRight, Copy, X } from 'lucide-svelte';

  export let openReport;
  export let closeReport;
  let dialog;
  let context = '';
  let kind = 'Bug';
  let summary = '';
  let details = '';
  let message = '';
  let manual = false;
  const categories = ['Bug', 'Balance', 'Suggestion', 'Other'];

  $: title = '[' + kind + '] ' + summary.trim();
  $: body = details.trim() + '\n\n---\nPerry Parry v0.5 / Web / ' + context;
  $: url = 'https://github.com/NoahM0508/PerryParry/issues/new?' + new URLSearchParams({title, body});
  $: ready = Boolean(summary.trim() && details.trim());
  $: tooLong = url.length > 2000;

  function clearReport() {
    summary = '';
    details = '';
    kind = 'Bug';
    message = '';
    manual = false;
    context = openReport();
  }

  function open() {
    const current = openReport();
    if (!summary && !details) context = current;
    message = '';
    manual = false;
    dialog.showModal();
  }

  async function copy() {
    try {
      await navigator.clipboard.writeText(title + '\n\n' + body);
      message = 'Copied. Paste it into a message to the developer.';
    } catch {
      manual = true;
      message = 'Select and copy the report below.';
    }
  }
</script>

<button class="feedback" aria-haspopup="dialog" on:click={open}>[ Feedback ]</button>
<dialog bind:this={dialog} aria-labelledby="feedback-title" on:close={closeReport}>
  <div class="heading">
    <h2 id="feedback-title">Feedback</h2>
    <button class="icon" title="Close" aria-label="Close feedback" on:click={() => dialog.close()}><X size={20}/></button>
  </div>
  <div class="context">
    <span>v0.5 / Web / {context}</span>
    <button disabled={!summary && !details} on:click={clearReport}>Clear</button>
  </div>
  <div class="categories" role="group" aria-label="Feedback type">
    {#each categories as category}
      <button aria-pressed={kind === category} on:click={() => { kind = category; message = ''; }}>
        {category}
      </button>
    {/each}
  </div>
  <label>Summary
    <input bind:value={summary} required maxlength="100" on:input={() => message = ''}/>
  </label>
  <label>Details
    <textarea bind:value={details} required maxlength="1500" rows="5" on:input={() => message = ''}
      placeholder={kind === 'Bug' ? 'What happened? What did you expect? How can we reproduce it?' : 'What worked, and what would you change?'}></textarea>
  </label>
  <p>GitHub reports are public and require sign-in. Review yours before posting. For private feedback, copy the report and message the developer.</p>
  <div class="actions">
    {#if ready && !tooLong}
      <a href={url} target="_blank" rel="noopener noreferrer">Review on GitHub <ArrowUpRight size={16}/></a>
    {:else}
      <button disabled>Review on GitHub <ArrowUpRight size={16}/></button>
    {/if}
    <button disabled={!ready} on:click={copy}><Copy size={15}/> Copy report</button>
  </div>
  <div class="notice" role="status">
    {message || (tooLong ? 'Too long for a GitHub link. Shorten the text or copy the report.' : '')}
  </div>
  {#if manual}
    <textarea readonly aria-label="Report to copy" value={title + '\n\n' + body} rows="4"></textarea>
  {/if}
</dialog>

<style>
  .feedback { min-height:42px; white-space:nowrap }
  .feedback:hover { text-decoration:underline; text-underline-offset:5px }
  dialog { color:#eee; background:#0c0c0c; border:1px solid #555; width:min(540px,94%); padding:20px 28px 12px; max-height:92dvh; margin:auto; font:14px/1.45 'Courier New',monospace }
  dialog::backdrop { background:#040404df }
  .heading,.actions,.categories { display:flex; align-items:center; justify-content:space-between }
  .heading { border-bottom:1px solid #444; padding-bottom:8px }
  h2 { margin:0; text-transform:uppercase; font-size:22px }
  p,.notice { font-size:13px; color:#bbb }
  .context { display:flex; align-items:center; justify-content:space-between; gap:10px; overflow-wrap:anywhere; margin:10px 0; color:#bbb; font-size:13px }
  .context button { min-height:34px; text-decoration:underline; text-underline-offset:3px }
  .context button:disabled { visibility:hidden }
  .categories button { flex:1 0 auto; border:1px solid #555; padding:9px 4px; color:#bbb }
  .categories button+button { border-left:none }
  .categories button[aria-pressed=true],.actions a { color:#080808; background:#eee; font-weight:bold }
  label { display:block; margin-top:16px }
  input,textarea { display:block; width:100%; min-height:40px; padding:9px; border:1px solid #555; margin-top:5px; background:#111; color:white; font:inherit; resize:vertical; border-radius:0 }
  input:focus,textarea:focus { outline:1px solid white }
  .actions { gap:10px; margin-top:18px; flex-wrap:wrap }
  .actions button,.actions a { display:flex; align-items:center; gap:8px; justify-content:center; min-height:42px; text-decoration:none; padding:8px 12px; border:1px solid #666 }
  .actions a:hover { background:#ccc }
  .actions button:disabled { color:#888; border-color:#444 }
  .notice { margin-top:10px; min-height:1.5em }
  @media(max-width:460px) {
    dialog { padding:10px 14px; font-size:13px }
    .categories button { font-size:12px }
    .actions > * { width:100% }
  }
</style>
