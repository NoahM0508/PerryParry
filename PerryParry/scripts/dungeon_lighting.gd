extends Node2D
## World-space lighting between the scenery and gameplay. No per-shot lights,
## screen copies, or changes to actor materials and HUD canvases.
const SHOT_BUDGET := 40
const FOE_BUDGET := 20
const FLASH_BUDGET := 10
const AMBER := Color("ff9140")
const MINT := Color("52efff")
const ROSE := Color("ff4768")
const GOLD := Color("ffcf52")
const VIOLET := Color("ba70ff")
static var falloff: Texture2D
var strength := 0.0
var dynamic := false
var seconds := 0.0
var bounds := Rect2()
var view := Rect2()
var visible_torches: Array[Vector2] = []
var dust: Array[Vector2] = []
var shot_count := 0
var foe_count := 0
var flashes: Array[Dictionary] = []
var mood: Color
@onready var fog := Node2D.new()
@onready var glow := Node2D.new()
@onready var sparks := Node2D.new()
var player
@onready var terrain := get_parent()

func _ready() -> void:
	name = "DungeonLighting"
	add_to_group("DungeonLighting")
	z_as_relative = false
	z_index = -1
	process_priority = 50
	player = get_tree().get_first_node_in_group("Player")
	var boss_room: bool = terrain.arena and terrain.get_parent().get_parent().scene_file_path.ends_with("boss_arena.tscn")
	mood = [Color("080b21"), Color("052526"), Color("380b0a")][UpgradeManager.depth-1]
	if boss_room:
		mood = [Color("160926"), Color("092e33"), Color("470d08")][UpgradeManager.depth-1]
	texture_filter = TEXTURE_FILTER_NEAREST
	for canvas in [fog,glow,sparks]:
		add_child(canvas)
	glow.material = CanvasItemMaterial.new()
	glow.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fog.draw.connect(_draw_shade)
	glow.draw.connect(_draw_lights)
	sparks.draw.connect(_draw_sparks)
	SettingsManager.lighting_changed.connect(refresh)
	refresh()

static func _make_falloff() -> Texture2D:
	var pixels := Image.create(96,96,false,Image.FORMAT_RGBA8)
	for y in range(96):
		for x in range(96):
			var r := Vector2(x-47.5,y-47.5).length() / 48.0
			var alpha := pow(maxf(0.0,1.0 - r*r),3.0) * (1.0 - minf(r,1.0)*0.75)
			pixels.set_pixel(x,y,Color(1,1,1,snappedf(alpha,1.0/48.0)))
	return ImageTexture.create_from_image(pixels)

func refresh() -> void:
	strength = SettingsManager.values.Lighting / 100.0
	dynamic = SettingsManager.values.Effects == 1
	visible = strength > 0.0
	set_process(visible)
	if not dynamic or not visible or SettingsManager.values.ReducedImpacts:
		flashes.clear()
	if not dynamic or not visible:
		shot_count = 0
		foe_count = 0
	if visible:
		if not falloff:
			falloff = _make_falloff()
		bounds = Rect2()
		_process(0.0)

func _process(delta: float) -> void:
	if dynamic:
		seconds += delta
		for i in range(flashes.size()-1,-1,-1):
			flashes[i].left -= delta
			if flashes[i].left <= 0:
				flashes.remove_at(i)
	view = get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	# Cache a padded region; camera shake and subpixel motion need no rescan.
	if not bounds.encloses(view.grow(16.0)) or bounds.size.x > view.size.x + 320.0:
		bounds = view.grow(96.0)
		visible_torches.clear()
		for point: Vector2 in terrain.torches:
			if bounds.grow(145.0).has_point(point):
				visible_torches.append(point)
		dust.clear()
		if dynamic:
			var first := Vector2i((bounds.position/96.0).floor())
			var last := Vector2i((bounds.end/96.0).ceil())
			for x in range(first.x,last.x):
				for y in range(first.y,last.y):
					var roll := hash([terrain.layout_seed,x,y,"dust"])
					var point := Vector2(x*96+12+roll%72,y*96+12+(roll>>8)%72)
					if terrain.floors.has(Vector2i((point/32.0).floor())):
						dust.append(point)
		fog.queue_redraw()
		sparks.queue_redraw()
	glow.queue_redraw()
	if dynamic:
		sparks.queue_redraw()

func _draw_shade() -> void:
	fog.draw_rect(bounds, Color(mood,0.54 * strength))

func _pool(center: Vector2, radius: float, tint: Color, energy: float) -> void:
	var size := Vector2.ONE * radius
	glow.draw_texture_rect(falloff,Rect2(center.round()-size,size*2.0),false,Color(tint,energy*strength))

func _draw_lights() -> void:
	if not is_instance_valid(player):
		return
	var origin := to_local(player.global_position)
	var ambient: Color = [Color("92caff"), Color("7fffd4"), Color("ff9562")][UpgradeManager.depth-1]
	_pool(origin,206,ambient,0.205)
	_pool(origin,76,Color("cfedff"),0.075)
	for point in visible_torches:
		var heat := 1.0
		if dynamic:
			heat += 0.05*sin(seconds*6.1+point.x) + 0.035*sin(seconds*13.4+point.y)
		var flame: Color = [AMBER, MINT, Color("ff491e")][UpgradeManager.depth-1]
		_pool(point + Vector2(0,18),136,flame,0.29*heat)
		_pool(point,48,flame,0.38*heat)
		_pool(point,16,GOLD,0.55*heat)
	for site in get_tree().get_nodes_in_group("DungeonSites"):
		var at := to_local(site.global_position)
		if not bounds.has_point(at) or not UpgradeManager.dungeon.has("sold") or site.spent():
			continue
		var color: Color = site.COLORS[site.kind]
		_pool(at,126,color,0.23)
		_pool(at,50,color,0.24)
	# Vault chests only enter the scene after the wall is breached.
	for chest in get_tree().get_nodes_in_group("Treasure"):
		if not chest.premium or UpgradeManager.dungeon.get("opened",{}).has(chest.room_id):
			continue
		var at := to_local(chest.global_position)
		if bounds.has_point(at):
			_pool(at,82,ROSE if chest.guarded else GOLD,0.26)
	for door in get_tree().get_nodes_in_group("Doors"):
		var at := to_local(door.global_position)
		if not bounds.has_point(at) or (not door.is_exit_door and UpgradeManager.dungeon.get("seals",{}).has(door.door_id)):
			continue
		var tint := MINT
		if door.is_boss_door or door.is_exit_door:
			tint = GOLD if door.is_unlocked else ROSE
		_pool(at,100,tint,0.26)
	if not dynamic:
		return
	if player.is_parrying:
		_pool(origin + player.parry_aim_direction * player.parry_range * 0.6,104,MINT,0.26)
	elif player.is_dashing:
		_pool(origin,76,MINT,0.24)
	_draw_combat()
	for flash in flashes:
		_pool(flash.point,flash.radius,flash.color,0.33*flash.left/flash.duration)

func _draw_combat() -> void:
	foe_count = 0
	for enemy in get_tree().get_nodes_in_group("Enemies"):
		var point := to_local(enemy.global_position)
		if not view.grow(40.0).has_point(point):
			continue
		if enemy.is_in_group("Boss"):
			var phase_tint: Color = [ROSE,AMBER,VIOLET][enemy.phase]
			_pool(point,155,phase_tint,0.35)
		elif enemy.elite != "":
			_pool(point,96,GOLD if enemy.elite == "warden" else VIOLET,0.31)
		else:
			_pool(point,40,ROSE,0.085)
		foe_count += 1
		if foe_count == FOE_BUDGET:
			break
	shot_count = 0
	# Cluster overlapping volleys so stacked shots cannot bleach the floor.
	var occupied := {}
	for shot in get_tree().get_nodes_in_group("Projectiles"):
		if not shot is Projectile or shot.is_queued_for_deletion():
			continue
		var point := to_local(shot.global_position)
		if not view.has_point(point):
			continue
		var tile := Vector2i((point/24.0).floor())
		if occupied.has(tile):
			continue
		occupied[tile] = true
		var tint := ROSE
		var size := 34.0
		if shot.is_parried:
			tint = MINT
		elif shot is Boulder:
			tint = GOLD if shot.core else (ROSE if shot.storm else VIOLET)
			size = 62.0 if shot.core else 42.0
		elif shot._friendly:
			tint = Color("8ad2ff") if shot.hit_effect == WeaponStats.HitEffect.FREEZE else GOLD
			if shot.hit_effect == WeaponStats.HitEffect.CHAIN:
				tint = VIOLET
		_pool(point,18.0 if shot.is_shrapnel else size,tint,0.19)
		shot_count += 1
		if shot_count == SHOT_BUDGET:
			break

func flash_at(at: Vector2, diameter: float, color: Color, duration: float) -> void:
	if not visible or not dynamic or duration <= 0 or SettingsManager.values.ReducedImpacts:
		return
	var point := to_local(at)
	for flash in flashes:
		if point.distance_squared_to(flash.point) < 40.0 * 40.0:
			flash.left = duration
			flash.duration = duration
			flash.color = color
			flash.radius = clampf(diameter*0.9,44.0,132.0)
			return
	if flashes.size() >= FLASH_BUDGET:
		flashes.pop_front()
	flashes.append({"point":point,"radius":clampf(diameter*0.9,44.0,132.0),
		"color":color,"left":duration,"duration":duration})

func _draw_sparks() -> void:
	for point in visible_torches:
		var height := 6 if not dynamic else 6 + roundi(1.5*sin(seconds*12.0+point.x))
		sparks.draw_rect(Rect2(point-Vector2(3,height),Vector2(6,height+2)),Color(AMBER,strength))
		sparks.draw_rect(Rect2(point-Vector2(1,height+2),Vector2(2,height+1)),Color(GOLD,strength))
		sparks.draw_rect(Rect2(point-Vector2(2,3),Vector2(4,4)),Color(Color("fff6bc"),strength))
		if not dynamic:
			continue
		for i in range(3):
			var age := fposmod(seconds*0.55 + point.x*0.03 + i*0.33,1.0)
			var drift := Vector2(sin(age*5.0+i)*7,-7-age*28)
			sparks.draw_rect(Rect2(point+drift.round(),Vector2(2,2)),Color(GOLD,(1.0-age)*strength))
	for point in dust:
		var drift := Vector2(9*sin(seconds*0.5+point.x),12*cos(seconds*0.4+point.y))
		var alpha := strength*(0.16 + 0.13*sin(seconds*1.5+point.x))
		sparks.draw_rect(Rect2((point+drift).round(),Vector2(2,2)),Color(Color("ffe2ac"),alpha))
