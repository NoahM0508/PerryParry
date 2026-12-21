extends SceneTree

const Catalog := preload("res://PerryParry/scripts/enemy_loadouts.gd")
const SHOT := preload("res://PerryParry/scenes/energy_projectile.tscn")
var failures := 0
var frame_us := PackedInt64Array()
var previous_us := 0
var peak_bytes := 0

func sample_frame() -> void:
	var now := Time.get_ticks_usec()
	if previous_us: frame_us.append(now - previous_us)
	previous_us = now
	peak_bytes = maxi(peak_bytes, OS.get_static_memory_usage())

func report_performance() -> void:
	process_frame.disconnect(sample_frame)
	var count := frame_us.size()
	check(count > 0, "Overtime frame samples")
	if count == 0: return
	frame_us.sort()
	print("Overtime process intervals / ", DisplayServer.get_name(), " / ", count,
		" samples / p50 ", frame_us[ceili(count * 0.50)-1], " us / p95 ", frame_us[ceili(count * 0.95)-1],
		" us / p99 ", frame_us[ceili(count * 0.99)-1], " us / max ", frame_us[-1],
		" us / peak static bytes ", peak_bytes)


func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func run() -> void:
	AudioServer.set_bus_mute(0, true)
	var manager = root.get_node("UpgradeManager")
	var ids := {}
	for upgrade in manager.player_upgrades + manager.parry_upgrades + manager.core_upgrades:
		check(not ids.has(upgrade.id) and not upgrade.id.is_empty(), "unique card " + upgrade.id)
		ids[upgrade.id] = true
	check(manager.player_upgrades.size() == 21, "21 Player cards")
	check(manager.parry_upgrades.size() == 15, "15 Parry cards")
	check(manager.core_upgrades.size() == 9, "9 Core cards")
	check(ids.size() == 45, "45 unique cards")
	check(Catalog.pools.size() == 6 and Catalog.CATALOG.size() == 17, "all rarities and equipment")
	for data in Catalog.CATALOG:
		var projectile = data.projectile_scene.instantiate()
		check(projectile is Projectile, "load " + data.weapon_name)
		projectile.free()
	await sweep_benchmark()
	if not "bench" in OS.get_cmdline_user_args():
		await overtime(manager)
	print("Stability failures: ", failures)
	if failures:
		quit(1)
	else:
		root.get_node("MusicManager").request_quit()

func sweep_benchmark() -> void:
	var world := Node2D.new()
	root.add_child(world)
	current_scene = world
	for i in range(18):
		var ally := CharacterBody2D.new()
		ally.add_to_group("Enemies")
		ally.position = Vector2(24+i*12,0)
		var shape := CollisionShape2D.new()
		shape.shape = CircleShape2D.new()
		shape.shape.radius = 4
		ally.add_child(shape)
		world.add_child(ally)
	var wall := StaticBody2D.new()
	wall.position = Vector2(300,0)
	var collider := CollisionShape2D.new()
	collider.shape = CircleShape2D.new()
	collider.shape.radius = 4
	wall.add_child(collider)
	world.add_child(wall)
	var shots: Array[Projectile] = []
	for i in range(256):
		var shot = SHOT.instantiate()
		shot.position = Vector2(0,50+i*12)
		shot.shooter = world.get_child(i%18)
		world.add_child(shot)
		shot.set_physics_process(false)
		shots.append(shot)
	await physics_frame
	await physics_frame
	var samples: Array[int] = []
	for i in range(150):
		var start := Time.get_ticks_usec()
		for shot in shots:
			shot._physics_process(1.0/60)
		if i >= 10:
			samples.append(Time.get_ticks_usec() - start)
	samples.sort()
	print("SWEEP 256 hostile shots / 18 allies: median ", samples[70], " us, p95 ", samples[133], " us")
	var probe := shots[0]
	probe.position = Vector2.ZERO
	probe.speed = 22000
	probe._physics_process(1.0/60)
	check(probe._finished and is_equal_approx(probe.position.x,296), "cross a full crowd and stop at wall in one tick")
	await process_frame
	world.queue_free()
	await process_frame
	check(get_nodes_in_group("Projectiles").is_empty(), "sweep cleanup")

func overtime(manager) -> void:
	manager.reset_run_state()
	manager.ai_level = 10
	manager.depth = 3
	seed(8542)
	change_scene_to_file("res://PerryParry/scenes/boss_arena.tscn")
	await scene_changed
	var director = current_scene.get_node("RunDirector")
	var player = current_scene.get_node("Perry")
	player.god_mode = true
	player.xp_to_next_level = 100000000
	await create_timer(1.1).timeout
	director._on_spawn_timer_timeout()
	await process_frame
	await process_frame
	get_first_node_in_group("Boss").die()
	await create_timer(2.7).timeout
	check(director.is_overtime_active, "overtime enabled")
	var peak_enemies := 0
	var peak_shots := 0
	var retired := 0
	var eligible := 0
	var initial_xp: int = player.current_xp
	# node_added runs before _ready merges a distant shard into another stack.
	var ledger := {"issued": 0}
	var track_drop := func(node: Node):
		if node.is_in_group("OvertimeXP"):
			ledger.issued += node.xp_amount
	node_added.connect(track_drop)
	var minutes := 5 if "long" in OS.get_cmdline_user_args() else 1
	var initial_nodes := get_node_count()
	var profile := "profile" in OS.get_cmdline_user_args()
	if profile: process_frame.connect(sample_frame)
	for i in range(3600 * minutes):
		await physics_frame
		# Make the long fixture cover the non-dropping guardian on every seed.
		if i == 178 * 60:
			director.events.pending = "Guardian Return"
		if i % 3600 == 3599:
			print("Minute ", (i+1)/3600.0, " nodes ",get_node_count()," orphans ",Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		var active := get_node_count_in_group("Enemies")
		peak_enemies = maxi(peak_enemies, active)
		peak_shots = maxi(peak_shots, get_node_count_in_group("Projectiles"))
		if i%300 == 299:
			for enemy in get_nodes_in_group("Enemies").slice(0,4):
				if enemy.xp_shard_scene:
					eligible += 1
				else:
					check(enemy.is_in_group("Boss") and enemy.trial and enemy.overtime_spawn, "Only returning guardians can lack an XP drop")
				enemy.die()
				retired += 1
	await create_timer(0.6).timeout
	if profile: report_performance()
	node_added.disconnect(track_drop)
	var distant := 0
	var loose := 0
	for shard in get_nodes_in_group("OvertimeXP"):
		if shard.is_queued_for_deletion(): continue
		loose += shard.xp_amount
		if not shard._in_range(): distant += 1
	var collected: int = player.current_xp - initial_xp
	print("Overtime XP eligible ", eligible, ", issued ", ledger.issued, ", collected ", collected, ", loose ", loose)
	check(distant <= 64, "distant XP stacks bounded")
	check(manager.enemy_xp(manager.ai_level) == 20 and eligible > 0, "flat overtime XP per eligible defeat")
	if minutes == 5:
		check(retired > eligible, "Guardian Return covered in long fixture")
	check(ledger.issued == 20 * eligible, "one base drop per eligible scripted defeat")
	check(collected + loose == ledger.issued, "no XP lost or duplicated during consolidation")
	print("OVERTIME peak enemies ",peak_enemies,", peak projectiles ",peak_shots,", defeated ",retired)
	check(peak_enemies > 5 and peak_enemies <= 18 and retired > 18 and peak_shots > 0, "tier 10 population and churn")
	manager.reset_run_state()
	change_scene_to_file("res://PerryParry/scenes/generated_dungeon.tscn")
	await scene_changed
	await physics_frame
	check(get_node_count_in_group("Enemies") == 0 and get_node_count_in_group("Projectiles") == 0, "fresh scene cleanup")
	change_scene_to_file("res://PerryParry/scenes/boss_arena.tscn")
	await scene_changed
	await physics_frame
	check(get_node_count() <= initial_nodes+5, "no accumulated scene nodes after return")
