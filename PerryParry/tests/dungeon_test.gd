extends SceneTree

const Layout = preload("res://PerryParry/scripts/dungeon_layout.gd")
const MAZE := "res://PerryParry/scenes/generated_dungeon.tscn"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func wait_nav(d) -> void:
	var deadline := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < deadline:
		await physics_frame
		if d.get_node("LevelNavigation").revision > 0:
			break
	check(d.get_node("LevelNavigation").revision > 0, "navigation finished baking")
	await physics_frame
	await physics_frame
	NavigationServer2D.map_force_update(d.get_world_2d().navigation_map)
	await physics_frame

func check_routes(planner, value: int) -> void:
	var blocked := {}
	for cell in planner.shortcut_cells:
		blocked[cell] = true
	for room in planner.rooms.values():
		if room.kind == "combat":
			for offset in planner.TEMPLATES[room.variant].breakable_cells:
				blocked[room.center + offset] = true
	var start: Vector2i = planner.rooms[Vector2i.ZERO].center
	var visited := {start:true}
	var stack := [start]
	while not stack.is_empty():
		var tile: Vector2i = stack.pop_back()
		for dir: Vector2i in Layout.DIRS:
			var cell := tile + dir
			if not visited.has(cell) and not blocked.has(cell) and planner.floor_cells.has(cell):
				visited[cell] = true
				stack.append(cell)
	for room in planner.rooms.values():
		check(visited.has(room.center), "room center reachable before wall breaks, seed %d" % value)
		if room.kind == "combat":
			for offset in planner.TEMPLATES[room.variant].spawn_cells:
				check(visited.has(room.center + offset), "reachable guards, seed %d" % value)
			var template = planner.TEMPLATES[room.variant]
			if not template.hazards.is_empty():
				check(visited.has(room.center + template.plate), "accessible disarm plate")

func run() -> void:
	var manager = root.get_node("UpgradeManager")
	var planner = load(MAZE).instantiate()
	var seen := {}
	for value in range(256):
		var rooms := Layout.generate(value)
		planner.floor_cells.clear()
		planner.shortcut_cells.clear()
		planner.rooms = rooms
		planner.used_seed = value
		planner._plan_floor()
		var variants := {}
		for room in rooms.values():
			if room.kind == "combat":
				variants[room.variant] = true
		check(variants.size() == 11, "eleven distinct combat layouts")
		seen.merge(variants)
		check_routes(planner, value)
		check(planner.vaults.size() == 2, "two vaults for seed %d" % value)
		for entry in planner.vaults:
			var center: Vector2i = planner.vaults[entry]
			check(not planner.floor_cells.has(center) and not planner.floor_cells.has(entry), "vault sealed")
			check(planner.floor_cells.has(entry - (center-entry).sign()), "vault entrance on floor edge")
		var depth := Layout.distances(rooms, Vector2i.ZERO)
		check(depth.size() == 16 and rooms == Layout.generate(value), "connected and repeatable")
		var ids := {}
		var shortcuts := 0
		for pos: Vector2i in rooms:
			var room: Dictionary = rooms[pos]
			if room.kind == "arena":
				ids[room.id] = true
			if room.kind == "boss":
				check(depth[pos] == depth.values().max(), "distant boss")
			if room.has("shortcut"):
				shortcuts += 1
				var ends := [room.kind, rooms[room.shortcut].kind]
				check(not ("start" in ends and "arena" in ends), "no spawn-to-trial bypass %d" % value)
		check(ids.has(1) and ids.has(2) and shortcuts == 1, "separate gates and shortcut")
	check(seen.size() == Layout.TEMPLATES.size(), "every combat template selected")
	planner.free()
	manager.dungeon = {"seed":42, "dead":{}, "broken":{}, "seals":{}, "cache":false}
	change_scene_to_file(MAZE)
	await scene_changed
	var d = current_scene
	d.perry.position = d.tiles.map_to_local(d.rooms[Vector2i.ZERO].center)
	await wait_nav(d)
	var map: RID = d.get_world_2d().navigation_map
	var deadline := Time.get_ticks_msec() + 5000
	while NavigationServer2D.map_get_closest_point(map, d.perry.position) == Vector2.ZERO and Time.get_ticks_msec() < deadline:
		await physics_frame
	for room in d.rooms.values():
		var goal: Vector2 = d.tiles.map_to_local(room.center)
		var path := NavigationServer2D.map_get_path(map, d.perry.position, goal, true)
		check(not path.is_empty() and path[-1].distance_to(goal) < 2, "physical route to "+str(goal))
		if room.kind == "combat":
			for offset: Vector2i in d.TEMPLATES[room.variant].spawn_cells:
				var spawn: Vector2 = d.tiles.map_to_local(room.center + offset)
				var route := NavigationServer2D.map_get_path(map, goal, spawn, true)
				check(not route.is_empty() and route[-1].distance_to(spawn) < 2, "reachable spawn at "+str(spawn))
	d.gates[0]._on_body_entered(d.perry)
	check(not d.gates[0].transitioning, "early boss blocked")
	var wall_count := get_nodes_in_group("DestructibleWalls").size()
	var cover := get_nodes_in_group("CombatCover")
	check(cover.size() >= 22 and wall_count == cover.size() + 3 + d.vaults.size(), "Combat cover, secrets and separate shortcut barricade")
	var broken_at: Vector2 = cover[0].position
	cover[0].take_damage(999)
	var spot: Vector2i = d.dormant.values()[0]
	d.perry.position = d.tiles.map_to_local(spot)
	await physics_frame
	await physics_frame
	var defenders := get_nodes_in_group("Enemies").filter(func(foe): return foe.patrol_path.is_empty())
	defenders.front().die()
	check(manager.dungeon.dead.size() == 1, "kill recorded")
	var initial: Dictionary = d.rooms.duplicate(true)
	var trial := 0
	for id in ([1,2,0] if "forward" in OS.get_cmdline_user_args() else [2,1,0]):
		var gate = d.gates[id]
		var entrance: Vector2 = gate.position
		d.perry.health = 65
		d.perry.position = entrance
		await scene_changed
		var room = current_scene
		var director = room.get_node("RunDirector")
		var exit_gate = room.get_node("ArenaDoor")
		var player = room.get_node("Perry")
		check(player.health == 65 and player.weapon_holder.get_weapon() != null, "player restored")
		exit_gate._on_body_entered(player)
		check(not exit_gate.transitioning, "no escape before first wave")
		if id == 0:
			check(room.scene_file_path.ends_with("boss_arena.tscn"), "boss destination")
			await create_timer(1.1).timeout
			director._on_spawn_timer_timeout()
			await process_frame
			await process_frame
			get_first_node_in_group("Boss").die()
			await create_timer(2.7).timeout
			check(not director.is_overtime_active and exit_gate.is_unlocked and exit_gate.descent_gate, "Ooze opens descent, not overtime")
			break
		trial += 1
		check(room.scene_file_path.ends_with("arena_room_%d.tscn" % trial), "trial destination")
		check(director.wave_enemy_counts.size() == (3 if trial == 1 else 5), "original wave count")
		# Exercise real spawning and director transitions without a full combat run.
		director.wave_enemy_counts.fill(1)
		if trial == 2:
			player.position = exit_gate.position
		await create_timer(1.1).timeout
		for wave in range(director.wave_enemy_counts.size()):
			director._on_spawn_timer_timeout()
			await process_frame
			await process_frame
			for foe in director.active_wave_enemies.duplicate():
				foe.queue_free()
			for i in range(4):
				await process_frame
		check(exit_gate.is_unlocked, "final wave opens exit")
		manager.record_arena_room_cleared()
		check(manager.cleared_arena_rooms_count == trial and manager.dungeon.seals.has(id), "only unique seals count")
		if trial == 2:
			check(exit_gate.awaiting_interact and not exit_gate.transitioning, "camped gate waits for explicit input")
			var interact := InputEventAction.new()
			interact.action = "E"
			interact.pressed = true
			exit_gate._unhandled_input(interact)
			check(exit_gate.transitioning, "interact without stepping off gate")
		for i in range(50):
			if exit_gate.transitioning:
				break
			player.move_and_collide(Vector2.UP * 3)
			await physics_frame
		check(exit_gate.transitioning, "walk back through arena exit")
		if not exit_gate.transitioning:
			print("Blocked at ",player.position)
			quit(1)
			return
		await scene_changed
		d = current_scene
		check(d.scene_file_path == MAZE and d.rooms == initial, "same dungeon on return")
		check(d.perry.position.distance_to(entrance + Vector2.DOWN*64) < 2, "return outside gate")
		check(get_nodes_in_group("DestructibleWalls").size() == wall_count - 1 and not get_nodes_in_group("CombatCover").any(func(w): return w.position == broken_at), "broken tile stays gone")
		d.gates[id]._on_body_entered(d.perry)
		check(not d.gates[id].transitioning, "no repeat trial")
		if trial == 1:
			d.gates[0]._on_body_entered(d.perry)
			check(not d.gates[0].transitioning, "one seal still locked")
	manager.reset_run_state()
	check(manager.dungeon.is_empty(), "new game clears maze")
	print("Dungeon checks: 256 layouts and actual scene transitions; failures: ", failures)
	quit(1 if failures else 0)
