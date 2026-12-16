extends RefCounted
## Each supplied strip is one row of square frames. Cache the atlases, not actors.
const HEROES := [
	[
		preload("res://PerryParry/assets/Perry/1 Pink_Monster/Pink_Monster_Idle_4.png"),
		preload("res://PerryParry/assets/Perry/1 Pink_Monster/Pink_Monster_Walk_6.png"),
		preload("res://PerryParry/assets/Perry/1 Pink_Monster/Pink_Monster_Run_6.png"),
		preload("res://PerryParry/assets/Perry/1 Pink_Monster/Pink_Monster_Hurt_4.png"),
		preload("res://PerryParry/assets/Perry/1 Pink_Monster/Pink_Monster_Death_8.png"),
		preload("res://PerryParry/assets/Perry/1 Pink_Monster/Pink_Monster_Attack1_4.png"),
	],
	[
		preload("res://PerryParry/assets/Perry/3 Dude_Monster/Dude_Monster_Idle_4.png"),
		preload("res://PerryParry/assets/Perry/3 Dude_Monster/Dude_Monster_Walk_6.png"),
		preload("res://PerryParry/assets/Perry/3 Dude_Monster/Dude_Monster_Run_6.png"),
		preload("res://PerryParry/assets/Perry/3 Dude_Monster/Dude_Monster_Hurt_4.png"),
		preload("res://PerryParry/assets/Perry/3 Dude_Monster/Dude_Monster_Death_8.png"),
		preload("res://PerryParry/assets/Perry/3 Dude_Monster/Dude_Monster_Attack1_4.png"),
	],
	[
		preload("res://PerryParry/assets/Perry/2 Owlet_Monster/Owlet_Monster_Idle_4.png"),
		preload("res://PerryParry/assets/Perry/2 Owlet_Monster/Owlet_Monster_Walk_6.png"),
		preload("res://PerryParry/assets/Perry/2 Owlet_Monster/Owlet_Monster_Run_6.png"),
		preload("res://PerryParry/assets/Perry/2 Owlet_Monster/Owlet_Monster_Hurt_4.png"),
		preload("res://PerryParry/assets/Perry/2 Owlet_Monster/Owlet_Monster_Death_8.png"),
		preload("res://PerryParry/assets/Perry/2 Owlet_Monster/Owlet_Monster_Attack1_4.png"),
	],
]
const BOSSES := [
	[
		preload("res://PerryParry/assets/EnemySprite/3 Ooze/Ooze_boss_walk.png"),
		preload("res://PerryParry/assets/EnemySprite/3 Ooze/Ooze_boss_run.png"),
		preload("res://PerryParry/assets/EnemySprite/3 Ooze/Ooze_boss_hurt.png"),
		preload("res://PerryParry/assets/EnemySprite/3 Ooze/Ooze_boss_death.png"),
		preload("res://PerryParry/assets/EnemySprite/3 Ooze/Ooze_boss_attack1.png"),
		preload("res://PerryParry/assets/EnemySprite/3 Ooze/Ooze_boss_attack2.png"),
		preload("res://PerryParry/assets/EnemySprite/3 Ooze/Ooze_boss_attack3.png"),
		preload("res://PerryParry/assets/EnemySprite/3 Ooze/Ooze_boss_attack4.png"),
		preload("res://PerryParry/assets/EnemySprite/3 Ooze/Ooze_boss_sneer.png"),
	],
	[
		preload("res://PerryParry/assets/EnemySprite/1 Mage/Mage_boss_walk.png"),
		preload("res://PerryParry/assets/EnemySprite/1 Mage/Mage_boss_run.png"),
		preload("res://PerryParry/assets/EnemySprite/1 Mage/Mage_boss_hurt.png"),
		preload("res://PerryParry/assets/EnemySprite/1 Mage/Mage_boss_death.png"),
		preload("res://PerryParry/assets/EnemySprite/1 Mage/Mage_boss_attack1.png"),
		preload("res://PerryParry/assets/EnemySprite/1 Mage/Mage_boss_attack2.png"),
		preload("res://PerryParry/assets/EnemySprite/1 Mage/Mage_boss_attack3.png"),
		preload("res://PerryParry/assets/EnemySprite/1 Mage/Mage_boss_attack4.png"),
		preload("res://PerryParry/assets/EnemySprite/1 Mage/Mage_boss_sneer.png"),
	],
	[
		preload("res://PerryParry/assets/EnemySprite/2 Demon/Demon_Boss_walk.png"),
		preload("res://PerryParry/assets/EnemySprite/2 Demon/Demon_Boss_run.png"),
		preload("res://PerryParry/assets/EnemySprite/2 Demon/Demon_Boss_hurt.png"),
		preload("res://PerryParry/assets/EnemySprite/2 Demon/Demon_Boss_death.png"),
		preload("res://PerryParry/assets/EnemySprite/2 Demon/Demon_Boss_attack1.png"),
		preload("res://PerryParry/assets/EnemySprite/2 Demon/Demon_Boss_attack2.png"),
		preload("res://PerryParry/assets/EnemySprite/2 Demon/Demon_Boss_attack3.png"),
		preload("res://PerryParry/assets/EnemySprite/2 Demon/Demon_Boss_attack4.png"),
		preload("res://PerryParry/assets/EnemySprite/2 Demon/Demon_Boss_sneer.png"),
	],
]
const DEMONS := [
	[
		preload("res://PerryParry/assets/EnemySprite/Tiny RPG Character Asset Pack 02 -Free Demon_A&Blood Monster_A/Characters(100x100 split)/Demon_A/Demon_A/Demon_A_Idle.png"),
		preload("res://PerryParry/assets/EnemySprite/Tiny RPG Character Asset Pack 02 -Free Demon_A&Blood Monster_A/Characters(100x100 split)/Demon_A/Demon_A/Demon_A_Walk.png"),
		preload("res://PerryParry/assets/EnemySprite/Tiny RPG Character Asset Pack 02 -Free Demon_A&Blood Monster_A/Characters(100x100 split)/Demon_A/Demon_A/Demon_A_Hurt.png"),
		preload("res://PerryParry/assets/EnemySprite/Tiny RPG Character Asset Pack 02 -Free Demon_A&Blood Monster_A/Characters(100x100 split)/Demon_A/Demon_A/Demon_A_Death.png"),
		preload("res://PerryParry/assets/EnemySprite/Tiny RPG Character Asset Pack 02 -Free Demon_A&Blood Monster_A/Characters(100x100 split)/Demon_A/Demon_A/Demon_A_Attack01.png"),
	],
	[
		preload("res://PerryParry/assets/EnemySprite/Tiny RPG Character Asset Pack 02 -Free Demon_A&Blood Monster_A/Characters(100x100 split)/Blood Monster_A/Blood Monster_A/Blood Monster_A_Idle.png"),
		preload("res://PerryParry/assets/EnemySprite/Tiny RPG Character Asset Pack 02 -Free Demon_A&Blood Monster_A/Characters(100x100 split)/Blood Monster_A/Blood Monster_A/Blood Monster_A_Walk.png"),
		preload("res://PerryParry/assets/EnemySprite/Tiny RPG Character Asset Pack 02 -Free Demon_A&Blood Monster_A/Characters(100x100 split)/Blood Monster_A/Blood Monster_A/Blood Monster_A_Hurt.png"),
		preload("res://PerryParry/assets/EnemySprite/Tiny RPG Character Asset Pack 02 -Free Demon_A&Blood Monster_A/Characters(100x100 split)/Blood Monster_A/Blood Monster_A/Blood Monster_A_Death.png"),
		preload("res://PerryParry/assets/EnemySprite/Tiny RPG Character Asset Pack 02 -Free Demon_A&Blood Monster_A/Characters(100x100 split)/Blood Monster_A/Blood Monster_A/Blood Monster_A_Attack01.png"),
	],
]
static var cache := {}

static func _frames(sheets: Array, names: Array, speeds: Array) -> SpriteFrames:
	var key: Texture2D = sheets[0]
	if cache.has(key):
		return cache[key]
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for i in range(sheets.size()):
		var sheet: Texture2D = sheets[i]
		var side := sheet.get_height()
		var anim: StringName = names[i]
		frames.add_animation(anim)
		frames.set_animation_speed(anim, speeds[i])
		frames.set_animation_loop(anim, anim in [&"Idle", &"Walk", &"Run"])
		for x in range(0, sheet.get_width(), side):
			var frame := AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2(x,0,side,side)
			frames.add_frame(anim, frame)
	cache[key] = frames
	return frames

static func hero(index: int) -> SpriteFrames:
	return _frames(HEROES[index], ["Idle","Walk","Dash","Flinch","Die","Parry"], [6,11,29,20,16,18])

static func boss(index: int) -> SpriteFrames:
	return _frames(BOSSES[index], ["Idle","Run","Hurt","Death","Cast1","Cast2","Cast3","Cast4","Sneer"], [5,11,16,10,13,13,13,13,8])

static func demon(large: bool) -> SpriteFrames:
	return _frames(DEMONS[int(large)], ["Idle","Walk","Hurt","Death","Attack"], [6,12,18,10,16])
