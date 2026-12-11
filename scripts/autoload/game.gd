extends Node
## Global game state (autoloaded as `Game`): points, round number, unlocked
## zones, the weapon database and the perk table.

signal points_changed(points: int, delta: int)
signal round_changed(round_number: int)
signal message(text: String)
signal game_over(rounds_survived: int)
signal zone_unlocked(zone: String)
signal player_registered(player: Player)
signal hit_confirmed(killed: bool, headshot: bool)

const STARTING_POINTS := 500
const PERK_LIMIT := 4
const WEAPON_DIR := "res://data/weapons"

## Every perk in the game. Perk machines look themselves up here by id.
var perk_info := {
	"iron_hide": {
		"name": "Iron Hide", "price": 2500, "color": Color(0.85, 0.15, 0.1),
		"desc": "Max health 100 -> 250",
	},
	"quick_hands": {
		"name": "Quick Hands", "price": 3000, "color": Color(0.2, 0.8, 0.35),
		"desc": "Reload twice as fast",
	},
	"rapid_fire": {
		"name": "Rapid Fire", "price": 2000, "color": Color(0.95, 0.55, 0.1),
		"desc": "Fire rate +33%",
	},
	"second_wind": {
		"name": "Second Wind", "price": 1500, "color": Color(0.2, 0.5, 0.95),
		"desc": "Get back up once when downed (lose your perks)",
	},
	"fleet_foot": {
		"name": "Fleet Foot", "price": 2000, "color": Color(0.9, 0.85, 0.2),
		"desc": "Move 15% faster",
	},
	"pack_mule": {
		"name": "Pack Mule", "price": 4000, "color": Color(0.55, 0.3, 0.85),
		"desc": "Carry a third weapon",
	},
}

var points := STARTING_POINTS
var round_number := 0
var is_over := false
var unlocked_zones: Array[String] = ["start"]
var player: Player
var weapons: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_input()
	_load_weapons()


func reset() -> void:
	points = STARTING_POINTS
	round_number = 0
	is_over = false
	unlocked_zones = ["start"]
	points_changed.emit(points, 0)
	round_changed.emit(round_number)


func register_player(p: Player) -> void:
	player = p
	player_registered.emit(p)


func add_points(amount: int) -> void:
	points += amount
	points_changed.emit(points, amount)


func try_spend(amount: int) -> bool:
	if points < amount:
		notify("Not enough points (need %d)" % amount)
		return false
	points -= amount
	points_changed.emit(points, -amount)
	return true


func notify(text: String) -> void:
	message.emit(text)


func unlock_zone(zone: String) -> void:
	if zone in unlocked_zones:
		return
	unlocked_zones.append(zone)
	zone_unlocked.emit(zone)


func is_zone_unlocked(zone: String) -> bool:
	return zone in unlocked_zones


func start_next_round() -> int:
	round_number += 1
	round_changed.emit(round_number)
	return round_number


func end_game() -> void:
	if is_over:
		return
	is_over = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game_over.emit(round_number)


func get_weapon(id: String) -> WeaponData:
	return weapons.get(id)


## Weapons the mystery box can give, excluding the ids in `exclude`.
func mystery_box_pool(exclude: Array[String] = []) -> Array[WeaponData]:
	var pool: Array[WeaponData] = []
	for w: WeaponData in weapons.values():
		if w.in_mystery_box and not (w.id in exclude):
			pool.append(w)
	return pool


func _load_weapons() -> void:
	var dir := DirAccess.open(WEAPON_DIR)
	if dir == null:
		push_error("Weapon folder missing: " + WEAPON_DIR)
		return
	for file in dir.get_files():
		var f := file.trim_suffix(".remap")
		if not f.ends_with(".tres"):
			continue
		var w := load(WEAPON_DIR + "/" + f) as WeaponData
		if w:
			weapons[w.id] = w


func _register_input() -> void:
	_key("move_forward", KEY_W)
	_key("move_back", KEY_S)
	_key("move_left", KEY_A)
	_key("move_right", KEY_D)
	_key("jump", KEY_SPACE)
	_key("sprint", KEY_SHIFT)
	_key("reload", KEY_R)
	_key("interact", KEY_E)
	_key("melee", KEY_V)
	_key("weapon_1", KEY_1)
	_key("weapon_2", KEY_2)
	_key("weapon_3", KEY_3)
	_key("weapon_next", KEY_Q)
	_key("pause", KEY_ESCAPE)
	_mouse("fire", MOUSE_BUTTON_LEFT)
	_mouse("aim", MOUSE_BUTTON_RIGHT)
	_mouse("weapon_next", MOUSE_BUTTON_WHEEL_DOWN)
	_mouse("weapon_prev", MOUSE_BUTTON_WHEEL_UP)


func _ensure_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


func _key(action: String, key: Key) -> void:
	_ensure_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


func _mouse(action: String, button: MouseButton) -> void:
	_ensure_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)
