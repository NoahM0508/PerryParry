# Perry Parry / Svelte site

Use Node 24 and npm from this directory. Run `npm ci` then `npm run dev`.
The SvelteKit homepage is in src/routes. index.html is the original standalone
flower study; it is not the built site. The two share flower.js.

The website reads the menu theme and Perry sprite from the adjacent assets
folder. The game loads only on Play. After changing game code or on a fresh
checkout, export Web from the **parent directory containing project.godot**
with Godot 4.8 and matching templates. For example, from that directory:

    godot --headless --path . --export-release Web

Keep the output together in PerryParry/website/static/game/index.html and
its sibling files. The Web preset is in export_presets.cfg beside
project.godot (outside the nested repo). To reproduce it without that file,
use Web, all resources, Thread Support off, canvas resize Adaptive, exclude
PerryParry/tests/* and PerryParry/website/* and use the path above.

Run `npm run check`, `npm run build`, then `npm run preview`.
No server-side app, account, or deployment credentials are needed locally.
The game expects keyboard and mouse or a controller; the launcher itself
also supports touch. The music button controls the homepage track only.

## GitHub Pages

Pushes to main run **Deploy Perry Parry**. To redeploy, select that workflow
in GitHub Actions, choose **Run workflow**, and select main. The workflow
exports Web with Godot 4.8 stable, checks the site with Node 24, and runs
`npm run deploy:pages`. It requests a Pages build explicitly because pushes
using the Actions token do not trigger branch-based builds automatically.
Keep Pages configured for the root of gh-pages.

For local validation or manual publishing, export the game first, then use
the commands below from this folder.

- `npm run build:pages` builds for /PerryParry/ into pages-dist/ and checks
  the Godot loader, package sizes and static assets. It never pushes.
- `npm run deploy:pages` rebuilds, then pushes only the compiled site and
  current Web export to the public NoahM0508/PerryParry gh-pages branch.
  Use only when ready to publish. Check distribution rights for all bundled
  content, including unused assets in the Godot pack. Git needs push access.
  This does not export Godot again, switch branches or commit to main.
  The push is a normal fast-forward. Verify the Pages build in Actions and
  test https://noahm0508.github.io/PerryParry/.
