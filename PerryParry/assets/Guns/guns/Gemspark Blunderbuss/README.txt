GEMSPARK BLUNDERBUSS - pixel fantasy arcane blunderbuss (cyan gem, gold bell mouth)
Transparent PNGs. 1x = native pixels, 8x = nearest-neighbour upscale (never smooth it).

gun_idle, gun_fire_1..3   30x17  faces right; recoil is the shift inside the cell
muzzle_flash_1..5         24x16  origin pixel (0,8) sits on the muzzle
bullet_1..4               14x6   loops while flying, tip faces right
hit_spark_1..4            13x13  play once where the bullet lands, centered on the hit point

Inside a gun frame: muzzle point (28,8) -> flash top-left (28,0)
Always place the flash at the idle muzzle point; the gun recoils underneath it.
Bullet top-left at spawn (29,5), moves +8 px per frame
Gun playback on a shot: fire_1, fire_2, fire_3, idle
Grip / rotation pivot inside a gun frame: (9,11). Use flip_v when aiming left.
Timing used in the preview: 50 ms per frame, a shot every 18 frames
sheets/ has each group as one horizontal strip.
