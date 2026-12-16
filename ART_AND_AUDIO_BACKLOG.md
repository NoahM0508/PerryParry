# 🎨 Art, VFX & Audio Backlog: *Perry Parry*

This is the final creative pass, after gameplay, save/continue and endgame work. Historical ideas here are references, not automatic approval for new upgrades or assets.

## Asset decisions and collection

- Use human-made artwork and music only. No AI-generated artwork or music. Reuse the existing licensed packs for prototypes and ask the developer for missing assets.
- [x] Phase 17: [Pixel Art Dungeon Asset Pack 32x32 Full Version by Kao](https://kaopxl.itch.io/pixel-art-dungeon-asset-pack-32x32-full-version). Purchased by the developer. Personal/commercial game use and modifications allowed; no resale or redistribution of the asset pack, including modified copies. Credit appreciated. Keep the archive, sheets and imports out of Git.
- Local setup: extract the six PNGs into `assets/tiles/Dungeon/Dungeon/` under PerryParry and run Godot import before export. D walls and its color variation, items and water use a 32px grid. animations: gates 64px rows at y=0/320, fire row 3, plates row 4, spikes row 8. animations chest: four 32px frames per row. Without the sheets, the free atlas and shape cues keep the game playable.
- [ ] Phase 17 follow-up: judge the new floor variants, sconces, cover contrast and plate warnings in busy fights at minimum and maximum lighting. Test the 0.90s warning, 0.46s active and 1.85s recovery in each landmark before changing timings.
- [ ] Environments: distinct floors, wall tops, faces, edges, corners, gates, breakable cover and decorative props for Catacombs, Hollow Keep and Inferno. Check tile scale against the current 32px world grid before reskinning.
- [ ] Traps: idle, warning, active and recovery frames. Check alignment with collision, contrast in each lighting mode and a readable cue without sound. Keep navigation and placement fair near gates and shops.
- [ ] Music and SFX: audit existing tracks, record creator permissions and credits, then fill missing cues. Verify loops, transitions, restart and mixer levels.
- [ ] Reconcile older checkboxes with the working build before sourcing: the maze already has collision-free floor props, chests, seeded ASCII, lighting, rarity feedback and pixel UI. Check crowded fights and classes in motion before replacing anything.
- [ ] Any new upgrade in this backlog needs a yes/no decision and a chance for the developer to request changes before implementation.

---

## 🛡️ Core Parry & Combat Systems

| Feature / Trigger | Visual Effect (VFX / Sprites) | Sound Effect (SFX) |
| :--- | :--- | :--- |
| **Parry Activation (Trigger)** | Procedural glowing directional arc/cone pointing at cursor with alpha fade (0.22s duration) | Optional light activation cue only; reserve the success sound for a catch |
| **Successful Parry (Hit)** | Bright flash sparks, small screen-space ring pulse, deflected bullet gets glowing trail | Crisp, punchy metallic "CLANG!" or energy chime |
| **Perfect Parry (Sweet Spot)** | Golden sparks burst, purple/gold tint on deflected bullet, 3-frame hitstop flash | Heavy resonant "PWONG!" or glass-shattering bass drop |
| **Parry Whiff (Missed)** | Dim gray dissipating vapor, subtle red flash on Parry cooldown icon | Dull metallic "clack" or hollow whiff buzz |
| **Parry Combo Counter** | Floating animated text popup (`x2`, `x3`, `x5 MAX!`) pulsing in size over Perry | Pitch-ascending hit chime on each consecutive parry |
| **Dash Strike (Vulnerable)** | Crackling electric trail during dash; cracked armor / broken shield icon over affected enemies | Electric sizzle / shield-break crunch |

---

## 🃏 New Upgrades Visual & Audio Needs

### Parry & Core Upgrades
1. **Focus Beam (`parry_accuracy`)**:
   - **VFX**: Tighter reflected-shot trails; never narrow the visible guard independently of its actual coverage.
   - **SFX**: High-frequency piercing deflection sound.
2. **Bullet Vortex (Gravitational Deflect)**:
   - **VFX**: Swirling inward gravitational distortion ring pulling bullet trails toward Perry.
   - **SFX**: Deep gravitational suction hum followed by a release pop.
3. **Kinetic Battery (Ammo on Deflect)**:
   - **VFX**: Tiny green energy spark flying from deflected bullet into Perry's weapon HUD ammo counter.
   - **SFX**: Metallic ammo chamber click / reload click.
4. **Chronoshift (Bullet Time)**:
   - **VFX**: Vignette desaturation (screen edges turn icy blue/grayscale) for the actual 0.5s local effect.
   - **SFX**: Muffled audio warp / ticking clock distortion.
5. **Disruption Field (`shockwave`)**:
   - **VFX**: Blue expanding EMP ring + lingering electrical sparks dancing over stunned enemies.
   - **SFX**: Low-frequency bass thud + electric crackle.

### Player Upgrades
6. **Shrapnel Rounds**:
   - **VFX**: Bullet collision creates 2–3 jagged glowing metal fragments ricocheting outward.
   - **SFX**: Glass/metal fracture shard clatter.
7. **Heavy Caliber (Piercing Rounds)**:
   - **VFX**: Longer, elongated bullet tracer leaving small entry/exit puff on pierced enemies.
   - **SFX**: Heavier gunshot punch with a hollow punching echo.
8. **Berserker / Adrenaline Overdrive**:
   - **VFX**: Pulsing red heartbeat vignette along screen edges when below 40% HP; Perry gets red after-image sprint trails.
   - **SFX**: Muffled heartbeat thump in background.
9. **Overclocked Chamber**:
   - **VFX**: Gun muzzle sparks orange fire on the final round; massive impact blast.
   - **SFX**: Loud, distinct warning click when down to 1 bullet + cannon-like blast on final shot.
10. **Demolitionist**:
    - **VFX**: Rubble particles and dust clouds when destructible walls break; sparkling loot beam on dropped shards.
    - **SFX**: Heavy stone crumbling / brick wall smashing sound.
11. **Emergency Discharge**:
    - **VFX**: Sudden 360-degree shockwave dome vaporizing all incoming projectiles.
    - **SFX**: Emergency siren blip + catastrophic explosive shockwave boom.
12. **Bounty Hunter**:
    - **VFX**: Golden tractor-beam lines connecting deflected kill spots to Perry as XP shards fly in.
    - **SFX**: Pleasant coin/crystal pickup chime cascade.
13. **Ricochet**:
    - **VFX**: Bright impact sparks on wall bounce; bullet switches to target-seeking trail.
    - **SFX**: Classic cartoonish/action "ricochet ping!"

---

## 🏰 World & Dungeon Environment
- **Modular Room Doors**: Flashing lock runes that change from glowing red (sealed) to green (open/cleared).
- **Arena Entry Gateway**: Demonic/alien lock seal with an interactive keyhole animation.
- **Boss Room Entrance**: Grand skull/hazard gateway with glowing eye sockets when keys are slotted.

---

## 👹 Boss Fight Rework Visuals
- **Phase 1**: Telegraphed bullet arcs with bright pink/neon parryable core bullets.
- **Phase 2 Enrage**: Boss eyes glow fiery red, steam/smoke venting from shoulders.
- **Charge Attack**: Red directional floor lane indicating oncoming rush.
- **Stunned State**: Spinning stars/dizzy icons with vulnerable core exposed to gunfire.

---

## Playtest additions | 2026-12-12

[Project context](PROJECT_CONTEXT.md) tracks priorities and implementation status. Entries above are effect ideas, not a list of implemented upgrades. In particular, Emergency Discharge and Bounty Hunter are proposals.

### Readability before polish

- [x] Clear the red parry tint after a dash or upgrade interruption without removing invulnerability. Align dash particles with movement, even when aiming elsewhere.
- [x] Show a pixel exclamation mark during attack wind-up and hide it on cancellation.
- [ ] Playtest warning contrast and clutter with several attackers in a crowded arena.
- [ ] Finalize distinct successful and missed parry cues. The current miss uses a pitched-down whoosh. Check player abilities, enemy attacks, healing, deaths, special abilities, music and each equipment sound.
- [ ] Pixel effects for firing, bullet impacts, taking damage, dash, Shockwave and Explosive Retaliation. Add enemy animation sets and distinct silhouettes as new enemy types are approved.
- [ ] Scale pickup particles and equipped/inventory highlights by rarity. Keep reload progress readable and cap particle density in crowded scenes.

### Dungeon art and collision

- [ ] Inspect `assets/tiles/Dungeon/free D.png` against the playtest reference: stone block, stemmed cup, barrel, pot, skull, hanging banner, bottle, chest and torch. Check source regions, pivots and actual collision in the generated TileSet, not just the old level. Do not assume the screenshot proves collision or animation.
- [ ] Mark each prop decorative, solid or destructible before placing it. Check collision overlays, navigation clearance, projectile hits and gate alignment. Ask the developer for manual collision painting only where needed.
- [ ] Improve depth using wall tops, faces, corners and floor transitions. Keep breakable cover identifiable. Use distinct two-seal boss and trial-door states; ordinary exploration doors should not suggest a wave lock.
- [ ] Inspect chest frames for an opening animation before requesting new sprites. Make the eventual chest a separate scene with closed, opening and looted states.
- [ ] Try subdued seeded ASCII outside the tilemap instead of flat gray. Compare static and reactive versions; keep motion optional and away from playable space.

### Interface

- [ ] Continue the upgrade screen's pixel frames and typography across remaining default Godot controls. Check the supplied SimplePixelArtUIpack and TinyPixelUI assets before sourcing replacements.
- [ ] Draw reload progress, difficulty bar, rarity accents, discovered map symbols, class portraits and upgrade slot states. Check scaled HUD, full pause map, loadout and settings together.
- [ ] Add an idle mascot and background for home. Cover pause, death, restart, class selection, upgrade browsing, hover, confirm, slider, rarity and pickup feedback.
