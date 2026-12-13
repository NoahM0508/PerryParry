AMETHYST TEMPEST - reload animation
Transparent PNGs. 1x = native pixels, 4x = nearest-neighbour upscale (never smooth it).
gun_idle is unchanged - use the one from the original Amethyst Tempest pack.

gun_reload_1..12  88x52  same cell and anchor as gun_idle, play in place
drum_drop_1..7    21x21  old drum: falls, spins, dissolves into fragments
drum_in_1..3      21x21  new drum rising into the socket, crystal already glowing

Sequence: unlatch, drum slides down (1-3), empty socket (4-6), new drum snaps in with a
cyan ring (7), charging handle racks back and releases (8-10), crystal flares (11), settle (12).
Drum slot: particle top-left = gun cell top-left + (34,26)
Offsets used in the preview (from the slot, per frame):
  drum_drop: [(0, 8), (1, 12), (1, 17), (2, 23), (2, 30), (3, 36), (3, 40)]
  drum_in:   [(0, 22), (0, 13), (0, 6)]

Timing used in the preview: 50 ms per tick, 38 ticks (reload itself is ticks 8-31):
tick 00: gun_idle
tick 01: gun_idle
tick 02: gun_idle
tick 03: gun_idle
tick 04: gun_idle
tick 05: gun_idle
tick 06: gun_idle
tick 07: gun_idle
tick 08: gun_reload_1
tick 09: gun_reload_2
tick 10: gun_reload_3
tick 11: gun_reload_4 + drum_drop_1
tick 12: gun_reload_4 + drum_drop_2
tick 13: gun_reload_5 + drum_drop_3
tick 14: gun_reload_5 + drum_drop_4
tick 15: gun_reload_5 + drum_drop_5
tick 16: gun_reload_5 + drum_drop_6
tick 17: gun_reload_6 + drum_drop_7
tick 18: gun_reload_6
tick 19: gun_reload_6 + drum_in_1
tick 20: gun_reload_6 + drum_in_2
tick 21: gun_reload_6 + drum_in_3
tick 22: gun_reload_7
tick 23: gun_reload_7
tick 24: gun_reload_8
tick 25: gun_reload_9
tick 26: gun_reload_9
tick 27: gun_reload_10
tick 28: gun_reload_11
tick 29: gun_reload_11
tick 30: gun_reload_12
tick 31: gun_reload_12
tick 32: gun_idle
tick 33: gun_idle
tick 34: gun_idle
tick 35: gun_idle
tick 36: gun_idle
tick 37: gun_idle
