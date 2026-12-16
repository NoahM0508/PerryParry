extends RefCounted

const Weapons := preload("res://PerryParry/scripts/enemy_loadouts.gd")
const Layout := preload("res://PerryParry/scripts/dungeon_layout.gd")
const SCENES := ["generated_dungeon", "arena_room_1", "arena_room_2", "boss_arena"]
const WORLD := ["dead","broken","opened","explored","landmarks","defenders","elite_dead",
	"return_at","ambush_visits","patrol_dead","disarmed","shortcuts","places"]
const RUN := ["depth","build_index","coins","dungeon_time","total_kills","rerolls_remaining",
	"purchased_hp","previous_pacts","band_kills","band_waves","band_points","overtime_scaling",
	"current_survival_time","return_door_id"]
const TIMERS := ["echo_timer","surge_timer","dash_cooldown_timer","parry_cooldown_timer",
	"passive_regen_bank","crit_overload_timer","quick_timer","wind_timer","momentum_timer","combo_timer"]
const COUNTS := ["shield","temp_shield","health","max_health","player_level","current_xp",
	"xp_to_next_level","parry_level","current_parry_xp","parry_xp_to_next","equipped_slot","combo_count","parry_streak"]
const ITEMS := ["heal","full","intro","reroll","parry","player","hp","item"]

static func number(v, low := 0.0, high := 1.0e12) -> bool:
	return (v is int or v is float) and is_finite(v) and v >= low and v <= high

static func whole(v, low := 0, high := 1000000000) -> bool:
	return number(v, low, high) and v == int(v)

static func pair(v, grid := false) -> bool:
	if not v is Array or v.size() != 2:
		return false
	for n in v:
		if not (whole(n,-160,160) if grid else number(n,-16384,16384)):
			return false
	return true

static func flags(d, keys: Array) -> bool:
	if not d is Dictionary:
		return false
	for key in d:
		if key not in keys or not d[key] is bool or not d[key]:
			return false
	return true

static func id_valid(id) -> bool:
	return id is String and id.length() == 32 and id.is_valid_hex_number(false)

static func weapon_id(item) -> String:
	return item.resource_path.get_file().get_basename() if item else ""

static func weapon(id):
	for item in Weapons.CATALOG:
		if weapon_id(item) == id:
			return item
	return null

static func runtime(state, item, upgrades) -> bool:
	if not state is Dictionary:
		return false
	if state.is_empty():
		return true
	if not item or not state.get("cooldown_reduced") is bool:
		return false
	var mag: int = item.magazine_size
	var capacity := maxi(mag + int(upgrades.player_levels.get("fire_rate",0)),
		ceili(mag * (1.0 + float(upgrades.player_bonus_values.get("fire_rate",0)))))
	if not whole(state.get("ammo"),0,capacity) or not whole(state.get("battery_rounds"),0,int(state.ammo)):
		return false
	for k in ["fire_left","reload_left","reload_duration"]:
		if not number(state.get(k),0,120):
			return false
	return state.reload_left <= state.reload_duration + 0.001

static func encode_world(d: Dictionary) -> Dictionary:
	var w := {"seed":str(d.seed),"cache":d.cache,"map_visible":d.get("map_visible",false),
		"seals":d.seals.keys(),"sold":d.sold,"shop_sales":d.get("shop_sales",{}),"blessings":d.blessings}
	if d.has("location"):
		w.location = [d.location.x,d.location.y]
	for key in WORLD:
		w[key] = []
		for point in d.get(key,{}):
			var value = d[key][point]
			if key == "defenders":
				value = value.map(func(cell): return [cell.x,cell.y])
			w[key].append([[point.x,point.y],value])
	return w

static func decode_world(w, seed_value: int, depth: int) -> Dictionary:
	var expected := seed_value if depth == 1 else hash([seed_value,"depth",depth])
	if not w is Dictionary or w.get("seed") != str(expected) or not w.get("cache") is bool or not w.get("map_visible") is bool:
		return {}
	if not w.get("seals") is Array or not flags(w.get("sold"), ITEMS) or not w.get("shop_sales") is Dictionary or not w.get("blessings") is Dictionary:
		return {}
	for shop in w.shop_sales:
		if shop not in ["arena1","arena2","boss"] or not flags(w.shop_sales[shop], ITEMS):
			return {}
	var choices := {"ember":["power","mend"],"stone":["armor","fortune"]}
	for kind in w.blessings:
		if not choices.has(kind) or w.blessings[kind] not in choices[kind]:
			return {}
	var d := {"seed":expected,"cache":w.cache,"map_visible":w.map_visible,"sold":w.sold,
		"shop_sales":w.shop_sales,"blessings":w.blessings,"seals":{}}
	for id in w.seals:
		if not whole(id,1,2) or d.seals.has(int(id)):
			return {}
		d.seals[int(id)] = true
	if w.has("location"):
		if not pair(w.location,true):
			return {}
		d.location = Vector2i(w.location[0],w.location[1])
	var rooms := Layout.generate(expected)
	for key in WORLD:
		if not w.get(key) is Array or w[key].size() > 18000:
			return {}
		d[key] = {}
		for row in w[key]:
			if not row is Array or row.size() != 2 or not pair(row[0],true):
				return {}
			var p := Vector2i(row[0][0],row[0][1])
			if d[key].has(p):
				return {}
			var v = row[1]
			if key in ["return_at","ambush_visits","defenders","disarmed"] and (not rooms.has(p) or rooms[p].kind != "combat"):
				return {}
			match key:
				"defenders":
					if not v is Array or v.is_empty() or v.size() > 64:
						return {}
					var offsets: Array[Vector2i] = []
					for cell in v:
						if not pair(cell,true):
							return {}
						var offset := Vector2i(cell[0],cell[1])
						if offset in offsets or abs(offset.x) > 16 or abs(offset.y) > 16:
							return {}
						offsets.append(offset)
					v = offsets
				"return_at":
					if not number(v): return {}
				"ambush_visits","landmarks":
					if not whole(v,-1 if key == "landmarks" else 0,2 if key == "landmarks" else 100000000): return {}
					v = int(v)
				"places":
					if v not in ["merchant","ember","stone","warden","tempest"]: return {}
				_:
					if not v is bool or not v: return {}
			d[key][p] = v
	return d

static func capture(m, player, scene: String) -> Dictionary:
	var state := {"version":2,"rules":m.rules.snapshot(),"layout":1,"scene":scene,"run_seed":str(m.run_seed),
		"arena_broken":m.arena_broken,
		"world":encode_world(m.dungeon),"current":m.records.current,"disabled":m.disabled_cards.keys(),
		"drops":{},"shards":m.scene_shards}
	for key in RUN:
		state[key] = m.get(key)
	var p: Dictionary = m.saved_player_data.duplicate()
	for key in TIMERS + ["combo_count","parry_streak"]:
		p[key] = player.get(key)
	p.upgrades = {}
	for deck in ["player","parry","core"]:
		for suffix in ["_levels","_bonus_values"]:
			p.upgrades[deck+suffix] = player.upgrades.get(deck+suffix)
	p.inventory_slots = p.inventory_slots.map(weapon_id)
	state.player = p
	for path in m.scene_dropped_weapons:
		var name: String = path.get_file().get_basename()
		state.drops[name] = []
		for drop in m.scene_dropped_weapons[path]:
			state.drops[name].append({"id":weapon_id(drop.stats),"runtime":drop.runtime,
				"point":[drop.position.x,drop.position.y]})
	return state

static func decode_player(m, p, hero: int) -> Dictionary:
	if not p is Dictionary or not p.get("upgrades") is Dictionary or not p.get("riposte_ready") is bool:
		return {}
	for k in COUNTS:
		if not whole(p.get(k)):
			return {}
		p[k] = int(p[k])
	for k in TIMERS:
		if not number(p.get(k),0,120): return {}
	if p.health < 1 or p.health > p.max_health or p.temp_shield > 25 or p.equipped_slot > 1:
		return {}
	if p.player_level < 1 or p.parry_level < 1 or p.current_xp >= p.xp_to_next_level or p.current_parry_xp >= p.parry_xp_to_next:
		return {}
	if p.combo_count > 5 or p.passive_regen_bank >= 1.0 or p.parry_xp_to_next != 8 + (p.parry_level-1)*6:
		return {}
	if p.xp_to_next_level != 20 * mini(36,5 + floori((p.player_level-1)*0.8)):
		return {}
	var up := PlayerUpgrades.new()
	for type in 3:
		var deck: String = ["player","parry","core"][type]
		var ranks = p.upgrades.get(deck+"_levels")
		var values = p.upgrades.get(deck+"_bonus_values")
		if not ranks is Dictionary or not values is Dictionary or ranks.size() != values.size():
			return {}
		if type < 2 and ranks.size() > up.max_upgrade_slots:
			return {}
		for id in ranks:
			var card: UpgradeData = m.get_upgrade_by_id(id)
			if not card or card.type != type or card.class_index not in [-1,hero]:
				return {}
			if not whole(ranks[id],1,100000 if card.uncapped else card.max_level):
				return {}
			var n := int(ranks[id])
			var low := card.bonus_for(UpgradeData.Rarity.COMMON,1) * n
			var high := card.bonus_for(UpgradeData.Rarity.MYTHIC,16) * n
			if not number(values.get(id),low-0.0001,high+0.0001):
				return {}
			if card.rarity_step > 0:
				var steps: float = (values[id] - low) / card.rarity_step
				if absf(steps - roundf(steps)) > 0.001: return {}
			ranks[id] = n
		up.set(deck+"_levels",ranks)
		up.set(deck+"_bonus_values",values)
	if (p.temp_shield > 0 and not up.parry_levels.has("ironclad_guard")) or (p.riposte_ready and not up.parry_levels.has("riposte_capacitor")):
		return {}
	if p.shield > (20 + int(up.core_bonus_values.get("rampart",0)) if hero == 1 else 0): return {}
	p.upgrades = up
	for key in ["inventory_slots","weapon_runtime"]:
		if not p.get(key) is Array or p[key].size() != 2: return {}
	for i in 2:
		var id = p.inventory_slots[i]
		var item = weapon(id)
		if (id != "" and not item) or not runtime(p.weapon_runtime[i],item,up): return {}
		p.inventory_slots[i] = item
	return p

static func scene_path(name: String) -> String:
	return "res://PerryParry/scenes/" + name + ".tscn"

static func valid_layout(state: Dictionary) -> bool:
	# Use the same pure planning steps as gameplay, without instantiating a scene.
	var plan = load("res://PerryParry/scripts/dungeon_generator.gd").new()
	plan.used_seed = state.world.seed
	plan.rooms = Layout.generate(plan.used_seed)
	plan._plan_encounters(int(state.depth))
	plan._plan_floor()
	var ok := check_cells(plan, state)
	plan.free()
	return ok

static func check_cells(plan, state: Dictionary) -> bool:
	var d: Dictionary = state.world
	var walls := {}
	var spawns := {}
	var allowed_chests: Array = plan.rewards.duplicate()
	for cell in plan.shortcut_cells:
		walls[cell] = true
	for entry in plan.vaults:
		walls[entry] = true
		if d.broken.has(entry):
			var center: Vector2i = plan.vaults[entry]
			allowed_chests.append(center)
			plan._fill(Rect2i(center-Vector2i(2,2),Vector2i(5,5)))
			plan.floor_cells[entry+(center-entry).sign()] = true
	var plate: Vector2i = plan.rooms[plan.landmark_pos].center + plan.TEMPLATES[plan.rooms[plan.landmark_pos].variant].plate
	walls[plate] = true
	for pos in plan.rooms:
		var room: Dictionary = plan.rooms[pos]
		if room.kind != "combat": continue
		var template = plan.TEMPLATES[room.variant]
		for offset in template.breakable_cells:
			walls[room.center+offset] = true
		if d.defenders.has(pos):
			for offset in template.spawn_cells:
				if offset not in d.defenders[pos]: return false
			for offset in d.defenders[pos]:
				if offset not in template.spawn_cells and not plan.floor_cells.has(room.center+offset): return false
				spawns[room.center+offset] = true
	for cell in d.dead:
		if not spawns.has(cell): return false
	var opened_vaults := 0
	for cell in d.opened:
		if cell not in allowed_chests: return false
		if cell in plan.vaults.values(): opened_vaults += 1
	# Prior floors are gone. Only grant counters that the current layout permits.
	if state.rules.vaults > 2 * (state.depth - 1) + opened_vaults: return false
	if state.rules.traps > state.depth - 1 + d.disarmed.size(): return false
	for cell in d.broken:
		if not walls.has(cell): return false
	for cell in d.disarmed:
		if cell != plan.landmark_pos or not d.broken.has(plate): return false
	for cell in d.patrol_dead:
		if not plan.floor_cells.has(cell): return false
	for cell in d.elite_dead:
		if not plan.rooms.values().any(func(room): return room.center == cell): return false
	for cell in d.places:
		if not plan.encounters.keys().any(func(key): return plan.rooms[key].center == cell and plan.encounters[key] == d.places[cell]): return false
	for cell in d.landmarks:
		if d.landmarks[cell] == -1:
			if cell not in plan.shortcut_cells: return false
		elif not plan.rooms.values().any(func(room): return room.kind in ["arena","boss"] and room.center + Vector2i.UP == cell and room.id == d.landmarks[cell]): return false
	for cell in d.explored:
		if not plan.floor_cells.has(cell): return false
	for cell in d.shortcuts:
		if cell not in plan.shortcut_cells: return false
	if state.scene == SCENES[0]:
		if not d.has("location") or not plan.floor_cells.has(d.location) or (walls.has(d.location) and not d.broken.has(d.location)):
			return false
		return plan.safe_chamber(d.location,d)
	return true

static func decode(m, raw, finalized: Dictionary) -> Dictionary:
	if not raw is Dictionary or not whole(raw.get("version"),1,2) or raw.get("layout") != 1 or raw.get("scene") not in SCENES:
		return {}
	var s: Dictionary = raw.duplicate(true)
	if not s.get("run_seed") is String or not s.run_seed.is_valid_int() or s.run_seed.length() > 10 or int(s.run_seed) < 0 or int(s.run_seed) > 4294967295:
		return {}
	if not whole(s.get("depth"),1,3) or not whole(s.get("build_index"),0,2):
		return {}
	for k in RUN:
		match k:
			"previous_pacts":
				if not s.get(k) is Dictionary: return {}
				for pact in s[k]:
					if pact not in ["ember","stone"] or not whole(s[k][pact],0,int(s.depth)-1): return {}
					s[k][pact] = int(s[k][pact])
			"overtime_scaling":
				if not s.get(k) is bool or s[k]: return {}
			"dungeon_time","current_survival_time":
				if not number(s.get(k)): return {}
			_:
				if not whole(s.get(k)): return {}
				s[k] = int(s[k])
	if s.band_points > 400 or s.return_door_id > 2 or s.purchased_hp > 120 or s.purchased_hp % 10 != 0:
		return {}
	if not valid_disabled(m,s.get("disabled")): return {}
	var band: int = s.depth - 1
	var points := mini(200,floori(200.0 * s.band_kills / m.ARENA_KILLS[band]))
	points += mini(200,floori(200.0 * s.band_waves / m.ARENA_WAVES[band]))
	if s.band_points != points or s.total_kills < s.band_kills or s.band_waves > m.ARENA_WAVES[band]: return {}
	var c = s.get("current")
	# RunRecords merges end-of-run fields later. Reject injected results.
	if not c is Dictionary or c.size() != 18 or not id_valid(c.get("run_id")) or finalized.has(c.run_id):
		return {}
	if c.get("hero") != m.BUILDS[s.build_index] or c.get("seed") != s.run_seed or not c.get("date") is String or c.get("wins") != 0:
		return {}
	if not m.records._valid_details(c) or not details(c):
		return {}
	for key in ["damage","blocked","parries","perfect","combo","shots","hits","attempts","catches","received"]:
		if not whole(c.get(key),0,1000000000000): return {}
		c[key] = int(c[key])
	var end := 0.0
	for i in c.splits.size():
		var split: Dictionary = c.splits[i]
		if split.depth != i+1 or not number(split.get("end"),end,s.dungeon_time): return {}
		end = split.end
	if s.version == 1:
		if s.has("rules"): return {}
		var defaults = m.Rules.new()
		defaults.legacy = true
		s.rules = defaults.snapshot()
	elif not m.Rules.valid_checkpoint(s.get("rules"),s.depth,c.splits.size()):
		return {}
	s.world = decode_world(s.get("world"),int(s.run_seed),s.depth)
	if s.world.is_empty(): return {}
	if not s.get("arena_broken") is Dictionary: return {}
	for name in s.arena_broken:
		if name not in SCENES.slice(1) or not s.arena_broken[name] is Array or s.arena_broken[name].size() > 1024: return {}
		for point in s.arena_broken[name]:
			if not pair(point): return {}
	var index := SCENES.find(s.scene)
	if index == 3:
		if s.depth == 3 or s.world.seals.size() != 2 or s.return_door_id != 0: return {}
	elif index > 0 and (s.world.seals.size() != index or not s.world.seals.has(s.return_door_id)):
		return {}
	if c.splits.size() != s.depth - 1 + int(index == 3): return {}
	s.player = decode_player(m,s.get("player"),s.build_index)
	if s.player.is_empty() or not s.get("drops") is Dictionary or not s.get("shards") is Dictionary:
		return {}
	if not s.drops.has(s.scene) or not s.shards.has(s.scene): return {}
	var up: PlayerUpgrades = s.player.upgrades
	var ember := int(s.previous_pacts.get("ember",0)) + int(s.world.blessings.get("ember") == "power")
	var max_hp := 100 + int(up.player_bonus_values.get("max_hp",0)) + int(s.purchased_hp) - 20 * ember
	if s.build_index == 1: max_hp += 20 + 2 * mini(10,int(up.core_bonus_values.get("parry_accuracy",0)))
	if s.build_index == 2: max_hp -= 15
	if "Glass Cannon" in s.rules.mods: max_hp = int(max_hp * 0.7)
	if s.player.max_health != maxi(1,max_hp): return {}
	for id in s.disabled:
		if s.player.upgrades.player_levels.has(id) or s.player.upgrades.parry_levels.has(id): return {}
	var drops := {}
	for name in s.drops:
		if name not in SCENES or not s.drops[name] is Array or s.drops[name].size() > 4096: return {}
		var path := scene_path(name)
		drops[path] = []
		for drop in s.drops[name]:
			if not drop is Dictionary or not pair(drop.get("point")): return {}
			var item = weapon(drop.get("id"))
			if not item or not runtime(drop.get("runtime"),item,s.player.upgrades): return {}
			drops[path].append({"position":Vector2(drop.point[0],drop.point[1]),"stats":item,"runtime":drop.runtime})
	s.drops = drops
	for name in s.shards:
		if name not in SCENES or not s.shards[name] is Array or s.shards[name].size() > 8192: return {}
		for shard in s.shards[name]:
			if not shard is Array or shard.size() != 3 or not pair(shard[0]) or not whole(shard[1],1,1000000) or not whole(shard[2],0,100000): return {}
	if not valid_layout(s): return {}
	return s

static func valid_disabled(m, ids) -> bool:
	if not ids is Array: return false
	var counts := [m.player_upgrades.size(),m.parry_upgrades.size()]
	var seen := {}
	for id in ids:
		if not id is String or seen.has(id): return false
		var data: UpgradeData = m.get_upgrade_by_id(id)
		if not data or data.type == 2: return false
		seen[id] = true
		counts[data.type] -= 1
	return counts[0] >= 6 and counts[1] >= 6

static func details(row: Dictionary) -> bool:
	if row.recent_hits.size() > 3 or row.splits.size() > 3 or row.sources.size() > 512: return false
	for key in ["shots","hits","attempts","catches","received"]:
		if not whole(row[key],0,1000000000000): return false
	for hit in row.recent_hits:
		if hit.source.length() > 256 or not number(hit.time) or not number(hit.amount): return false
	for key in row.sources:
		if key.length() > 256 or not number(row.sources[key]): return false
	for split in row.splits:
		for key in ["depth","seconds","level","parry","tier","coins"]:
			if not number(split[key]): return false
	return true
