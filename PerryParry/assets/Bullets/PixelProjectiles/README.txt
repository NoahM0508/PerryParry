================================================================
 PIXEL PROJECTILES  (v1.0)
 PIXEL FX SERIES - Pack A2 - everything that flies, for ANY pixel game
================================================================
Bullets, tracers, plasma, arrows and bolts, fireballs, magic orbs, thrown weapons, rockets and missiles, lasers and
modular beams, trails, muzzle flashes, projectile hits, bullet-hell shots and shell casings. Same FX64 palette, rules,
database columns and engine layout as Pack A1 (Super Pixel Effects), so both packs drop in together.

----------------------------------------------------------------
HONEST COUNT
----------------------------------------------------------------
163 original animations - 1,455 original frames (counted by code: global md5 dedupe over every frame cell in the
pack, empty cells skipped; a frame that appears twice counts once).
NOT counted in those numbers (listed for transparency):
  8-direction sheets: rotated / mirrored rows (U, UL, L, DL, D, DR) .. 18 sheets, 1064 frames
  element / colour recolors (Recolors/ folder) ........................ 39 animations, 358 frames
  rotations / shifts <= 3 px / mirrors found among originals ........... 0 frames (checked by code)
Per category (originals):
  01_Bullets                13 animations    104 frames
  02_Arrows_Bolts           14 animations    113 frames
  03_Fireballs              11 animations    124 frames
  04_Magic_Orbs             23 animations    242 frames
  05_Thrown_Weapons         20 animations    154 frames
  06_Missiles_Rockets        7 animations     56 frames
  07_Lasers_Beams           21 animations    182 frames
  08_Trails                 10 animations    120 frames
  09_Muzzle_Flashes         13 animations     80 frames
  10_Projectile_Hits        13 animations    103 frames
  11_Bullet_Hell_Shots      11 animations    111 frames
  12_Casings_Shot_Debris     7 animations     66 frames

----------------------------------------------------------------
DIRECTIONS
----------------------------------------------------------------
Every projectile flies to the RIGHT. Key projectiles also have an UP-RIGHT (45 deg) version that is rasterised natively
from the same geometry (not a pixel rotation - the diagonal is redrawn, so lines stay clean). Spritesheets/8_Directions/
holds one sheet per key projectile with 8 rows: R, UR, U, UL, L, DL, D, DR (only R and UR are drawn; the other rows are
exact 90-degree rotations / mirrors and are tagged 'rotated'). Any other angle: rotate the right-facing sprite in your
engine (keep nearest-neighbour filtering), or snap to the closest of the 8 rows for the crispest look.
Spinning thrown weapons (shuriken, knives, axes, boomerangs, chakram, grenades...) are drawn natively at every angle.

----------------------------------------------------------------
FOLDERS
----------------------------------------------------------------
  01_Bullets ... 12_Casings_Shot_Debris  horizontal strips: name_WxH_Nf.png (N frames of W x H, left -> right)
  Spritesheets/                          grid sheets (column count in the file name) + 8_Directions/
  Recolors/                              element swaps (fire / ice / poison / holy / void / electric / magic), potion colours
  Data/fx_database.json + .csv           name, file, sheet, cell size, frames, fps, duration, loop/once, anchor + anchor_px,
                                         hit_frame / spawn frame, directions, blend tip, tag, tileable
  Data/eight_direction_sheets.json       the 8-direction sheets (row order, cell, frames, fps)
  Engine/Godot4/  Engine/Unity/          SpriteFrames .tres per category, Unity import notes
  Example_Scenes/  Previews/  Palette/   6 example screens, overview pages + GIFs, FX64 palette files

----------------------------------------------------------------
USING PROJECTILES
----------------------------------------------------------------
  - Anchor: flight loops anchor at the nose / tip (pivot in the database) - put that point on the projectile's position.
  - Loops: flight loops, orbs, beams and trails loop seamlessly (checked by code) - play them while the projectile moves.
  - Spawn order: muzzle flash (hit_frame 0) + shell eject -> projectile loop -> hit effect (hit_frame = damage frame).
  - Casts: fireball_launch / staff cast: spawn the flying projectile on hit_frame.
  - Modular beams: beam_start + any number of beam_mid tiles + beam_end (all 32 px, same loop length -> stay in sync).
    beam_mid and the trails are tileable and touch their cell edges by design (tileable column in the database).
  - Trails: attach the right end of a trail to the projectile; tile it for longer trails.
  - Bullet-hell shots have a dark contrast rim so they read on any background; hitbox tip: use ~40% of the cell.
  - Blend tip: 'additive look' rows also look great with additive blending on dark scenes; normal blending always works
    (no semi-transparent pixels anywhere).

----------------------------------------------------------------
ENGINE SETUP (short)
----------------------------------------------------------------
  Godot 4: Engine/Godot4/README_GODOT.txt (Nearest filter, load the .tres, offset = -anchor_px, rotate the node for aim).
  Unity: Engine/Unity/UNITY_IMPORT_NOTES.txt (PPU 16, Point, Grid By Cell Size, pivot from anchor_px).
  GameMaker: 'Import Strip Image' with frames = N from the file name, origin = anchor_px, image_angle = direction.

----------------------------------------------------------------
PALETTE - FX64 (shared with the whole PIXEL FX series)
----------------------------------------------------------------
Same 66-colour FX64 palette as Pack A1 (files in Palette/). Effects have no outline (glow edges); solid objects (bullets,
arrows, knives, rockets, bombs, casings) use the series outline K #2b1e2f.

----------------------------------------------------------------
HOW A2 FITS THE SERIES
----------------------------------------------------------------
  A1  Super Pixel Effects        impacts, slashes, dust, smoke, fire, sparkles, rings, auras, portals, electric, water, liquids, light, pickups, deaths
  A2  Projectiles                bullets, arrows, fireballs, orbs, missiles, trails, muzzle flashes
  A3  Explosions                 small to huge blasts, debris, mushroom clouds, chain explosions
  A4  Elemental Magic            fire / ice / earth / wind / water / nature / holy / void spells
  A5  Sci-Fi FX                  lasers, shields, warp, holograms, tech sparks
  A6  Status & Buff FX           poison, burn, freeze, stun, shield, haste, sleep icons + overlays
  A7  Weather & Environment FX   rain, snow, fog, leaves, fireflies, lightning
  A8  UI & Pickup FX             button pops, rarity glows, number pops, reward bursts
  Use A1 hit sparks / explosions-lite with these projectiles today; A3 Explosions adds the big booms.
  Sister series (same palette + rules): PIXEL BESTIARY (monsters, bosses) and PIXEL ARSENAL (heroes, weapons, ships).
  The example scenes use castle art from the free 16x16 Pixel series as backgrounds.

----------------------------------------------------------------
MADE WITH
----------------------------------------------------------------
Made with AI assistance - programmatically generated pixel art (Python + Pillow), reviewed and curated. Cleanup pass
(no orphan pixels, no speckle, pixel-perfect lines, palette enforced) + a verifier that checks every frame.
