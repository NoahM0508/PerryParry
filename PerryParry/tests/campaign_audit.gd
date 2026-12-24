extends SceneTree
## Run with --fixed-fps 60 --script ... -- <seed> <starting card> [legacy-strafe] [core-only] [ooze <hero>].
## Standard campaign inputs only after granting the controlled starting ranks.
var manager
var waypoint := Vector2.ZERO
var previous := Vector2.ZERO
var detour := Vector2.ZERO
var until_tick := 0
var tick := 0
var stages := []
var pressure_frames := 0
var moving_frames := 0
var last_progress := 0
var respect_cover := false
var core_only := false
var invalid_attempts := 0
var skipped_threat_frames := 0
var boss_frames := {}
var boss_hits := []

func record_hit(hp: int, _maximum: int) -> void:
	var boss = get_first_node_in_group("Boss")
	if not boss: return
	var record = manager.records.last if manager.records.current.is_empty() else manager.records.current
	var hits = record.recent_hits
	if hits.is_empty() or hits.front().time != manager.dungeon_time: return
	var hit = hits.front().duplicate()
	hit.merge({"phase":boss.phase_title(),"tick":tick,"hp":hp,"charging":boss.charging})
	if boss_hits.is_empty() or boss_hits.back() != hit:
		boss_hits.append(hit)

func _initialize() -> void:
	run.call_deferred()

func tap(action: String) -> void:
	for down in [true,false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func aim(direction: Vector2) -> void:
	for i in [2,3]:
		var event := InputEventJoypadMotion.new()
		event.axis = i
		event.axis_value = direction[i-2]
		Input.parse_input_event(event)
	Input.flush_buffered_events()

func total_xp(player) -> int:
	# Reconstruct cumulative player XP from Perry.level_up thresholds.
	var total: int = player.current_xp
	for level in range(1,player.player_level):
		total += 20 * mini(36,5 + floori((level-1)*0.8))
	return total

func snapshot(player) -> Dictionary:
	var record = manager.records.last if manager.records.current.is_empty() else manager.records.current
	return {"tick":tick,"seconds":manager.dungeon_time,"scene":current_scene.name,
		"depth":manager.depth,"tier":manager.difficulty_tier(),"hp":player.health,
		"level":player.player_level,"kills":manager.total_kills,"xp":total_xp(player),
		"received":record.received,"shots":record.shots,"hits":record.hits,
		"parries":record.parries,"seals":manager.cleared_arena_rooms_count,
		"close_frames":pressure_frames,"active_frames":moving_frames}

func choose(player) -> void:
	var picker = get_first_node_in_group("UpgradeScreen")
	if not picker or picker.state != picker.State.CHOOSING: return
	if picker.offered_cards.is_empty() or player.health < player.max_health * 0.42:
		picker.skip_upgrade()
		return
	var best = picker.offered_cards[0]
	for card in picker.offered_cards:
		if card.upgrade.id.to_lower() in ["armor","damage_buff","attack_speed","life_steal","bullet_dup","ricochet","focus_beam"]:
			best = card
	picker.select_card(best)
	picker.confirm_upgrade()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not args[0].is_valid_int() or args[1] not in ["baseline","quickdraw","fire_rate","velocity_rounds","heavy_caliber"]:
		printerr("Expected <seed> <starting card> [legacy-strafe] [core-only] [ooze <hero>]")
		quit(1)
		return
	respect_cover = "legacy-strafe" not in args
	core_only = "core-only" in args
	var layout := int(args[0])
	var grant := args[1]
	seed(layout)
	manager = root.get_node("UpgradeManager")
	var audit := "ooze" in args
	manager.build_index = manager.BUILDS.find(args[-1]) if audit else 0
	if manager.build_index < 0:
		printerr("Append ooze Perry|Guardian|Runner")
		quit(1)
		return
	manager.start_mode("Standard",[],layout)
	await scene_changed
	var hero = current_scene.get_node("Perry")
	if grant != "baseline":
		var data = manager.get_upgrade_by_id(grant)
		for rarity in [0,2,5]:
			var card = manager.build_card(data,hero.upgrades)
			card.rarity = rarity
			card.bonus_amount = data.bonus_for(rarity,manager.RARITY_MULTIPLIERS[rarity])
			if not manager.apply_card(card,hero.upgrades):
				quit(1)
				return
		hero.rebuild_stats()
	var last_scene := 0
	var kills := 0
	var damage := 0
	var result := {}
	var outcome := "limit"
	for frame in 240000:
		await physics_frame
		tick = frame
		if not current_scene: continue
		var player = current_scene.get_node_or_null("Perry")
		if not player: continue
		if player.god_mode:
			quit(1)
			return
		if last_scene != current_scene.get_instance_id():
			last_scene = current_scene.get_instance_id()
			waypoint = player.position
			last_progress = tick
			if audit: player.health_changed.connect(record_hit)
			stages.append(snapshot(player))
			print("GATE ",JSON.stringify(stages.back()))
		if player.health <= 0 or manager.records.current.get("wins",0):
			outcome = "death" if player.health <= 0 else "clear"
			result = snapshot(player)
			break
		if audit:
			if not manager.records.current.splits.is_empty():
				outcome = "ooze_clear"
				result = snapshot(player)
				break
			var boss = get_first_node_in_group("Boss")
			if boss and not paused:
				var phase: String = boss.phase_title()
				boss_frames[phase] = boss_frames.get(phase,0) + 1
		if manager.total_kills != kills or damage != manager.records.current.damage:
			last_progress = tick
			kills = manager.total_kills
			damage = manager.records.current.damage
		if tick - last_progress > 7200:
			outcome = "stalled"
			result = snapshot(player)
			break
		if paused:
			choose(player)
		else:
			play(player)
		if tick % 600 == 0 or tick == 239999:
			result = snapshot(player)
			print("SAMPLE ",JSON.stringify(result))
	result.merge({"respect_cover":respect_cover,"seed":str(layout),"grant":grant,"outcome":outcome,"stages":stages,
		"splits":manager.records.last.splits if manager.records.current.is_empty() else manager.records.current.splits})
	if audit:
		result.merge({"core_only":core_only,"invalid_attempts":invalid_attempts,
			"skipped_threat_frames":skipped_threat_frames,"hero":args[-1],"boss_frames":boss_frames,"boss_hits":boss_hits})
	print("AUDIT ", JSON.stringify(result))
	quit()

func play(player) -> void:
	moving_frames += 1
	var nearest
	var distance := INF
	for enemy in get_nodes_in_group("Enemies"):
		var gap: float = player.position.distance_to(enemy.global_position)
		if gap < distance:
			distance = gap
			nearest = enemy
	if distance < 100: pressure_frames += 1
	var goal: Vector2 = player.position
	var gate = current_scene.get_node_or_null("ArenaDoor")
	if "gates" in current_scene:
		var index := 1 if not manager.dungeon.seals.has(1) else (2 if not manager.dungeon.seals.has(2) else 0)
		goal = current_scene.gates[index].position
	elif gate and gate.is_unlocked: goal = gate.position
	elif nearest: goal = nearest.global_position
	if tick % 10 == 0 or waypoint.distance_to(player.position) < 9:
		var path := NavigationServer2D.map_get_path(player.get_world_2d().navigation_map,player.position,goal,true)
		waypoint = goal
		for point in path:
			if point.distance_to(player.position) > 9:
				waypoint = point
				break
	var move: Vector2 = player.position.direction_to(waypoint)
	if tick % 45 == 0:
		if previous.distance_to(player.position) < 15:
			detour = Vector2.RIGHT.rotated(tick * 2.39996)
			until_tick = tick + 25
		previous = player.position
	var direction: Vector2 = player.position.direction_to(nearest.global_position) if nearest else move
	# Follow the navigation route until the nearest foe is visible. The old
	# strafe policy remains available for comparisons with the original study.
	if nearest and distance < 215 and (not gate or not gate.is_unlocked) and (
			not respect_cover or player.parry_path_is_clear(player.global_position,nearest.global_position)):
		move = direction.orthogonal() * (1 if tick%180 < 90 else -1) - direction * clampf((145-distance)/45,-0.7,1.5)
	if tick < until_tick: move = detour
	var danger := 95.0
	var incoming := false
	var invalid := false
	var skipped := false
	for shot in get_nodes_in_group("Projectiles"):
		if shot.get("shooter") == player: continue
		var offset: Vector2 = shot.global_position - player.position
		if offset.length() < danger and shot.get("direction") != null and shot.direction.dot(offset.normalized()) < -0.65:
			var non_core: bool = shot is Boulder and not shot.core
			if core_only and non_core:
				skipped = true
				continue
			invalid = non_core
			danger = offset.length()
			direction = offset.normalized()
			incoming = true
	if skipped: skipped_threat_frames += 1
	if tick%3 == 0 or incoming: aim(direction)
	if incoming and not player.is_parrying and player.parry_cooldown_timer <= 0:
		if invalid: invalid_attempts += 1
		tap("Space")
	for action in ["Right","Left","Up","Down"]: Input.action_release(action)
	if abs(move.x) > 0.15: Input.action_press("Right" if move.x > 0 else "Left",min(1,abs(move.x)))
	if abs(move.y) > 0.15: Input.action_press("Down" if move.y > 0 else "Up",min(1,abs(move.y)))
	if nearest: Input.action_press("Left Click")
	else: Input.action_release("Left Click")
	if gate and player.position.distance_to(gate.position) < 48 and tick%15 == 0: tap("E")
