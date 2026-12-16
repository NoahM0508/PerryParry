extends RefCounted

const Roles := preload("res://PerryParry/scripts/enemy_roles.gd")
const Vents := preload("res://PerryParry/scripts/trap_room.gd")
const LENGTH := {"Swarm":15,"Brute Force":15,"Elite Hunt":20,"Crossfire":15,"Furnace Surge":12,"Guardian Return":20}
var elapsed := 0.0
var next := 30
var pending := ""
var active := ""
var previous := ""
var until := 0.0
var guardian_ready := 180
var guardian
var defeated := false
var guardian_kind := 0
var vents
var anchor := Vector2.ZERO
var sent := 0
var due := 0.0

func choose(rules) -> String:
	var pool := ["Swarm","Brute Force","Crossfire"]
	if next >= 90: pool.append_array(["Elite Hunt","Furnace Surge"])
	if next >= guardian_ready and not is_instance_valid(guardian): pool.append("Guardian Return")
	pool.erase(previous)
	rules.shuffle(pool,"events")
	return pool.front()

func tick(d, delta: float) -> void:
	var player = d.get_tree().get_first_node_in_group("Player")
	if not player or player.health <= 0: return
	elapsed += delta
	if active != "" and elapsed >= until:
		var won := active != "Guardian Return" or defeated
		if won:
			UpgradeManager.rules.events += 1
			player.hud.show_banner_message(active + " cleared  /  +750 base", Color("90ffd4"),2.0)
		if is_instance_valid(vents): vents.queue_free()
		active = ""
	if pending == "" and elapsed >= next-5:
		pending = choose(UpgradeManager.rules)
		player.hud.show_banner_message(pending + " in 5s", Color("ffe092"),4.8)
	if elapsed >= next:
		active = pending
		previous = active
		pending = ""
		until = next + LENGTH[active]
		next += 30
		sent = 0
		due = elapsed
		defeated = false
		player.hud.show_banner_message("%s  /  %ds" % [active,LENGTH[active]],Color("ffac84"),2.0)
		if active == "Guardian Return": guardian_kind = int(UpgradeManager.rules.roll("guardians") >= 0.5)
		if active == "Furnace Surge":
			vents = Vents.new()
			vents.setup_surge(player,[Vector2i.ZERO,Vector2i(-3,0),Vector2i(3,0)])
			d.get_parent().add_child(vents)
			vents.global_position = player.global_position
	if active == "" or elapsed < due: return
	match active:
		"Swarm":
			# Extra half-waves between the regular four-second pulses.
			for i in 3:
				if not spawn(d,player,Roles.Kind.IMP): break
			due += 4.0
		"Brute Force":
			if sent < 3 and spawn(d,player,Roles.Kind.BRUTE): due += 1.5
		"Elite Hunt":
			if sent < 2 and spawn(d,player,Roles.Kind.BRUTE if sent == 0 else Roles.Kind.IMP,"warden" if sent == 0 else "tempest"):
				due += 2.0
		"Crossfire":
			if spawn(d,player,Roles.Kind.SENTRY): due += 2.5
		"Guardian Return":
			if sent == 0 and spawn(d,player,-1,"",guardian_kind):
				guardian_ready = next - 30 + 120

func spawn(d, player, role: int, elite := "", kind := -1) -> bool:
	var points: Array = d.open_points(player)
	if points.is_empty():
		due = elapsed + 0.4
		return false
	var point = points.front()
	if sent > 0 and active in ["Elite Hunt","Crossfire"]:
		for candidate in points:
			if candidate.global_position.distance_squared_to(anchor) > point.global_position.distance_squared_to(anchor):
				point = candidate
	anchor = point.global_position
	var enemy = d.spawn_single_enemy(point,kind,role,elite)
	if kind >= 0:
		guardian = enemy
		guardian.defeated.connect(func(): defeated = true)
	sent += 1
	return true
