extends "res://PerryParry/tests/dungeon_test.gd"

var d
var manager
var room_pos: Vector2i
var center: Vector2i

func visit(cell: Vector2i) -> void:
	d.perry.position = d.tiles.map_to_local(cell)
	d.get_node("Perry/Camera2D").force_update_scroll()
	d._physics_process(0.0)

func run() -> void:
	manager = root.get_node("UpgradeManager")
	manager.reset_run_state()
	manager.dungeon = {"seed":42, "dead":{}, "broken":{}, "seals":{}, "cache":false}
	change_scene_to_file(MAZE)
	await scene_changed
	d = current_scene
	d.set_physics_process(false)
	d.perry.set_physics_process(false)
	for template in d.TEMPLATES:
		check(template.spawn_cells.size() >= 3, "increased initial population")
		for cell in template.spawn_cells + template.breakable_cells:
			check(template.floors.any(func(rect): return rect.has_point(cell)), "cover and enemies on floor")
			check(cell not in template.cover_cells, "no solid wall overlap")
		for spawn in template.spawn_cells:
			check(spawn not in template.breakable_cells, "no spawn in cover")
	for pos in d.rooms:
		if d.rooms[pos].kind != "combat":
			check(not d.dormant.has(pos), "special room excluded")
	room_pos = d.dormant.keys()[0]
	center = d.rooms[room_pos].center
	var template = d.TEMPLATES[d.rooms[room_pos].variant]
	var start: Vector2i = d.rooms[Vector2i.ZERO].center
	visit(start)
	check(get_nodes_in_group("Enemies").is_empty(), "no spawn in starting room")
	visit(center)
	var defenders := get_nodes_in_group("Enemies").filter(func(foe): return foe.patrol_path.is_empty())
	check(defenders.size() == template.spawn_cells.size(), "every original defender spawned")
	for foe in defenders:
		foe.set_physics_process(false)
		foe.xp_shard_scene = null
		foe.floor_weapon_scene = null
		foe.death_sound = null
	visit(start)
	manager.dungeon_time += 30
	visit(center)
	check(d.reinforcements.is_empty(), "unfinished room cannot receive reinforcements")
	for foe in defenders:
		foe.die()
	await create_timer(0.55).timeout
	var original_dead: Dictionary = d.run.dead.duplicate()
	check(original_dead.size() == defenders.size(), "original defenders recorded")
	manager.dungeon_time += 60
	visit(center + Vector2i.RIGHT)
	check(d.reinforcements.is_empty(), "no timer spawn while camping")
	visit(start)
	var departure: float = manager.dungeon_time
	paused = true
	await create_timer(0.2, true).timeout
	check(is_equal_approx(manager.dungeon_time, departure), "pause freezes return clock")
	paused = false
	visit(center)
	check(d.reinforcements.is_empty(), "no refill on immediate reversal")
	visit(start)
	manager.dungeon_time += d.return_delay + 1.0
	var approach := center + (start - center).sign() * Vector2i(0, 15)
	if approach == center:
		approach = center + Vector2i.LEFT * 15
	d.run.ambush_visits[room_pos] = 0
	visit(approach)
	check(d.reinforcements.size() == 2, "two fresh enemies on approach")
	var coins: int = manager.coins
	for foe in d.reinforcements:
		foe.set_physics_process(false)
		check(not root.get_visible_rect().has_point(foe.get_global_transform_with_canvas().origin), "spawn outside camera")
		check(foe.position.distance_to(d.perry.position) >= 160, "spawn away from Perry")
		foe.xp_shard_scene = null
		foe.floor_weapon_scene = null
		foe.die()
	check(manager.coins == coins + 6, "each ambusher pays a two-coin bonus")
	visit(center)
	await create_timer(0.55).timeout
	await process_frame
	await physics_frame
	check(d.reinforcements.is_empty(), "departed enemies removed from cap")
	visit(start)
	manager.dungeon_time += d.return_delay + 1.0
	d.nearby_limit = 1
	for i in range(2):
		visit(approach)
		check(d.reinforcements.is_empty(), "quiet returns between ambushes")
		visit(center)
		visit(start)
		manager.dungeon_time += d.return_delay + 1.0
	visit(approach)
	check(d.reinforcements.size() == 1 and d.nearby_limit == 1, "repeat visits respect nearby budget")
	check(d.run.dead == original_dead, "refill never resets original kills")
	visit(center + Vector2i.RIGHT * 40)
	check(d.reinforcements.is_empty(), "distant reinforcements retire")
	manager.ai_level = 10
	d.nearby_limit = 7
	var next_pos: Vector2i = d.dormant.keys()[0]
	var next_template = d.TEMPLATES[d.rooms[next_pos].variant]
	visit(start)
	var roster = d._defender_cells(next_pos, next_template)
	check(roster.size() == next_template.spawn_cells.size() + 3, "tier 10 adds three defenders")
	for offset in roster:
		var spot: Vector2i = d.rooms[next_pos].center + offset
		check(d.floor_cells.has(spot) and not d.wall_cells.has(spot), "tier extras on open floor")
	check(d._defender_cells(room_pos, template).size() == defenders.size(), "old rooms keep their roster")
	await process_frame
	print("Backtracking finished: ", failures, " failure(s)")
	quit(1 if failures else 0)
