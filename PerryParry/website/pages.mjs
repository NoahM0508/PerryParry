import { buildIcons, buildPwa } from './pwa.mjs';
import { execFileSync } from 'node:child_process';
import { copyFileSync, mkdtempSync, readFileSync, readdirSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('.', import.meta.url));
const out = join(root, 'pages-dist');
const repository = 'https://github.com/NoahM0508/PerryParry.git';
const ref = 'refs/heads/gh-pages';
const publish = process.argv.includes('--publish');
const game = [
  'index.html', 'index.js', 'index.pck', 'index.wasm', 'index.png', 'index.icon.png',
  'index.apple-touch-icon.png', 'index.audio.worklet.js', 'index.audio.position.worklet.js'
];

function validateGame(directory) {
  const path = name => join(directory, 'game', name);
  const config = readFileSync(path('index.html'), 'utf8').match(/const GODOT_CONFIG = (.+);/);
  if (!config) throw Error('Expected a Godot Web export in static/game. See README.md.');
  const { fileSizes } = JSON.parse(config[1]);
  for (const name of game) {
    const size = statSync(path(name)).size;
    if (!size || (['index.pck','index.wasm'].includes(name) && fileSizes[name] !== size)) {
      throw Error('Incomplete Godot Web export: ' + name);
    }
  }
}

validateGame(join(root, 'static'));
const installFiles = buildIcons(join(root, 'static'));
execFileSync(process.execPath, ['node_modules/vite/bin/vite.js', 'build'], {
  cwd: root, stdio: 'inherit',
  env: { ...process.env, PERRY_PAGES: '1', BASE_PATH: '/PerryParry' }
});
validateGame(out);
writeFileSync(join(out, '.nojekyll'), '');
copyFileSync(join(root, 'LUCIDE-LICENSE.txt'), join(out, 'LUCIDE-LICENSE.txt'));

// Publish only the static output. Do not push the preview, source or arbitrary files in static/.
const files = [...installFiles, 'index.html', '.nojekyll', 'LUCIDE-LICENSE.txt', ...game.map(name => 'game/' + name)];
for (const entry of readdirSync(join(out, '_app'), {recursive: true, withFileTypes: true})) {
  if (!entry.isFile()) continue;
  const file = resolve(entry.parentPath, entry.name).slice(out.length + 1).replaceAll('\\', '/');
  if (!/^_app\/(version\.json|immutable\/[\w./-]+\.(js|css|mp3|png|woff2))$/.test(file)) {
    throw Error('Review unexpected Svelte output before publishing: ' + file);
  }
  files.push(file);
}
if (!files.some(file => file.startsWith('_app/immutable/entry/start.'))) {
  throw Error('Svelte entry point missing');
}
buildPwa(out, files);
const bytes = files.reduce((total, file) => total + statSync(join(out, file)).size, 0);
console.log('Pages: ' + files.length + ' files, ' + (bytes/1e6).toFixed(1) + ' MB');
if (publish) publishSite();

function publishSite() {
  // A separate Git index keeps the game developer's current branch and staging area untouched.
  const dir = mkdtempSync(join(tmpdir(), 'perry-pages-'));
  const git = (...args) => execFileSync('git', ['-c', 'core.autocrlf=false', ...args], {
    cwd: dir, encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit']
  }).trim();
  git('init', '-q', '-b', 'gh-pages');
  const remote = git('ls-remote', '--heads', repository, ref);
  if (remote) {
    git('fetch', '--depth=1', repository, ref);
    git('update-ref', ref, 'FETCH_HEAD');
    if (!git('ls-tree', '--name-only', 'HEAD').split('\n').includes('.nojekyll') ||
        !git('ls-tree', '-r', '--name-only', 'HEAD', 'game/index.pck')) {
      throw Error('Unexpected content on gh-pages. Inspect the branch manually.');
    }
  }
  git('--work-tree=' + out, 'add', '-f', '--', ...files);
  if (remote && !git('diff', '--cached', '--name-only')) {
    console.log('Pages already has this build.');
    return;
  }
  git('commit', '-q', '-m', 'Publish Perry Parry web build');
  git('push', repository, 'HEAD:' + ref);
  console.log('Pushed ' + git('rev-parse', '--short', 'HEAD') + ' to gh-pages.');
}
