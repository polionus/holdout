extends Light3D
## Makes a light flicker. "fire" wavers continuously; "faulty" is mostly
## steady with occasional dropouts, like a dying fluorescent tube.

@export_enum("fire", "faulty") var mode := "fire"
@export var strength := 1.0

var _base := 1.0
var _t := 0.0
var _off_timer := 0.0
var _next_glitch := 2.0


func _ready() -> void:
	_base = light_energy
	_t = randf() * 100.0


func _process(delta: float) -> void:
	_t += delta
	if mode == "fire":
		var wave := sin(_t * 11.0) * 0.12 + sin(_t * 23.0 + 1.3) * 0.08 + randf() * 0.12
		light_energy = _base * (0.85 + wave * strength)
		return
	_next_glitch -= delta
	if _next_glitch <= 0.0:
		_off_timer = randf_range(0.05, 0.4)
		_next_glitch = randf_range(1.5, 7.0)
	if _off_timer > 0.0:
		_off_timer -= delta
		light_energy = _base * (0.05 if randf() < 0.7 else 0.8)
	else:
		light_energy = _base
