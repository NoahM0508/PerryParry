MINI ARCANE REPEATER - tiny pixel fantasy machine gun (max 28x16)
Transparent PNGs. 1x = native pixels, 8x = nearest-neighbour upscale (never smooth it).

gun_idle, gun_fire_1..3   28x16  faces right; recoil is the shift inside the cell
muzzle_flash_1..5         20x15  origin pixel (1,7) sits on the muzzle
bullet_1..4               12x5   loops while flying, tip faces right
hit_spark_1..4            13x13  play once where the bullet lands, centered on the hit point

Inside a gun frame: muzzle point (26,7) -> flash top-left (25,0)
Bullet top-left at spawn (16,5), moves +8 px per frame; hide pixels left of x=27 until it clears the barrel
Gun playback on a shot: fire_1, fire_2, fire_3, idle   (idle pulse: idle <-> fire_3)
Timing used in the preview: 50 ms per frame, a shot every 4 frames
sheets/ has each group as one horizontal strip.
