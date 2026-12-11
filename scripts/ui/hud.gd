extends CanvasLayer
## On-screen HUD: round, points, ammo, perks, prompts, messages, damage
## vignette, crosshair and the game-over screen. Built in code.

var _round_label: Label
var _points_label: Label
var _ammo_label: Label
var _weapon_label: Label
var _prompt_label: Label
var _message_label: Label
var _perk_row: HBoxContainer
var _vignette: ColorRect
var _crosshair: Control
var _cross_bars: Array[ColorRect] = []
var _scope: ColorRect
var _game_over: ColorRect
var _game_over_label: Label
var _message_time := 0.0
var _hitmarker := 0.0
var _player: Player


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.color = Color(0.5, 0.0, 0.0, 0.0)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_vignette)

	_round_label = _label(root, 84, Color(0.7, 0.05, 0.05), HORIZONTAL_ALIGNMENT_LEFT)
	_place(_round_label, 0, 1, 0, 1, 40, -140, 400, -30)
	_perk_row = HBoxContainer.new()
	_perk_row.add_theme_constant_override("separation", 8)
	root.add_child(_perk_row)
	_place(_perk_row, 0, 1, 0, 1, 44, -190, 400, -146)

	_points_label = _label(root, 40, Color(1.0, 0.85, 0.3), HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_points_label, 1, 1, 1, 1, -420, -180, -40, -130)
	_ammo_label = _label(root, 44, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_ammo_label, 1, 1, 1, 1, -420, -120, -40, -66)
	_weapon_label = _label(root, 24, Color(0.85, 0.85, 0.85), HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_weapon_label, 1, 1, 1, 1, -520, -62, -40, -28)

	_prompt_label = _label(root, 26, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER)
	_place(_prompt_label, 0.5, 0.5, 0.5, 0.5, -500, 70, 500, 110)
	_message_label = _label(root, 40, Color(0.95, 0.9, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	_place(_message_label, 0.5, 0, 0.5, 0, -600, 60, 600, 130)

	_crosshair = Control.new()
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair)
	_place(_crosshair, 0.5, 0.5, 0.5, 0.5, 0, 0, 0, 0)
	# Four bars; their gap follows the weapon's current spread.
	for i in 4:
		var bar := ColorRect.new()
		bar.size = Vector2(2, 9) if i < 2 else Vector2(9, 2)
		bar.color = Color(1, 1, 1, 0.85)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_crosshair.add_child(bar)
		_cross_bars.append(bar)
	_layout_crosshair(6.0)

	_scope = ColorRect.new()
	_scope.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/scope.gdshader")
	_scope.material = sm
	_scope.visible = false
	root.add_child(_scope)
	root.move_child(_scope, 0)

	_game_over = ColorRect.new()
	_game_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over.color = Color(0, 0, 0, 0.75)
	_game_over.visible = false
	root.add_child(_game_over)
	_game_over_label = _label(_game_over, 48, Color(0.9, 0.1, 0.1), HORIZONTAL_ALIGNMENT_CENTER)
	_game_over_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	Game.points_changed.connect(_on_points_changed)
	Game.round_changed.connect(_on_round_changed)
	Game.message.connect(show_message)
	Game.game_over.connect(_on_game_over)
	Game.hit_confirmed.connect(_on_hit_confirmed)
	Game.player_registered.connect(_bind_player)
	if Game.player:
		_bind_player(Game.player)
	_on_points_changed(Game.points, 0)
	_on_round_changed(Game.round_number)


func _bind_player(p: Player) -> void:
	_player = p
	p.health_changed.connect(_on_health_changed)
	p.ammo_changed.connect(_on_ammo_changed)
	p.perks_changed.connect(_on_perks_changed)
	p.prompt_changed.connect(func(t: String) -> void: _prompt_label.text = t)
	_on_ammo_changed(p.current_weapon())


func _process(delta: float) -> void:
	_message_time -= delta
	_message_label.modulate.a = clampf(_message_time, 0.0, 1.0)
	_hitmarker = maxf(0.0, _hitmarker - delta)
	_crosshair.modulate = Color(1, 0.2, 0.2) if _hitmarker > 0.0 else Color(1, 1, 1)
	if _player:
		_crosshair.visible = not _player.is_aiming() and not _player.is_dead
		_scope.visible = _player.is_scoped() and not _player.is_dead
		if _crosshair.visible:
			# Spread angle to pixels at the current field of view.
			var cam := _player.camera
			var half := tan(deg_to_rad(cam.fov) * 0.5)
			var px := tan(deg_to_rad(_player.current_spread())) / half * get_viewport().get_visible_rect().size.y * 0.5
			_layout_crosshair(clampf(px, 4.0, 90.0))


func _layout_crosshair(gap: float) -> void:
	_cross_bars[0].position = Vector2(-1, -gap - 9)
	_cross_bars[1].position = Vector2(-1, gap)
	_cross_bars[2].position = Vector2(-gap - 9, -1)
	_cross_bars[3].position = Vector2(gap, -1)


func show_message(text: String) -> void:
	_message_label.text = text
	_message_time = 3.0


func _on_points_changed(points: int, delta: int) -> void:
	_points_label.text = str(points)
	if delta == 0:
		return
	var pop := _label(_points_label.get_parent(), 28, Color(1, 0.9, 0.4) if delta > 0 else Color(1, 0.3, 0.3), HORIZONTAL_ALIGNMENT_RIGHT)
	pop.text = ("+%d" if delta > 0 else "%d") % delta
	_place(pop, 1, 1, 1, 1, -560, -176, -430, -136)
	var tween := pop.create_tween()
	tween.tween_property(pop, "position:y", pop.position.y - 40.0, 0.8)
	tween.parallel().tween_property(pop, "modulate:a", 0.0, 0.8)
	tween.finished.connect(pop.queue_free)


func _on_round_changed(r: int) -> void:
	_round_label.text = str(r) if r > 0 else ""


func _on_health_changed(current: float, maximum: float) -> void:
	_vignette.color.a = (1.0 - current / maximum) * 0.55


func _on_ammo_changed(w: WeaponInstance) -> void:
	if w == null:
		_ammo_label.text = ""
		_weapon_label.text = ""
		return
	_ammo_label.text = "%d / %d" % [w.mag, w.reserve]
	_weapon_label.text = w.display_name()
	_weapon_label.modulate = Color(0.8, 0.55, 1.0) if w.upgraded else Color(1, 1, 1)


func _on_perks_changed(perks: Array[String]) -> void:
	for c in _perk_row.get_children():
		c.queue_free()
	for id in perks:
		var info: Dictionary = Game.perk_info.get(id, {})
		var icon := ColorRect.new()
		icon.custom_minimum_size = Vector2(40, 40)
		icon.color = info.get("color", Color.WHITE)
		var letter := _label(icon, 24, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER)
		letter.set_anchors_preset(Control.PRESET_FULL_RECT)
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		letter.text = String(info.get("name", "?")).substr(0, 1)
		_perk_row.add_child(icon)


func _on_hit_confirmed(killed: bool, _headshot: bool) -> void:
	_hitmarker = 0.15 if killed else 0.06


func _on_game_over(rounds: int) -> void:
	_game_over.visible = true
	_prompt_label.text = ""
	var word := "round" if rounds == 1 else "rounds"
	_game_over_label.text = "YOU DIED\n\nYou survived %d %s\n\nPress R to restart" % [rounds, word]


func _label(parent: Node, size: int, color: Color, align: HorizontalAlignment) -> Label:
	var l := Label.new()
	var settings := LabelSettings.new()
	settings.font_size = size
	settings.font_color = color
	settings.outline_size = 6
	settings.outline_color = Color(0, 0, 0, 0.8)
	l.label_settings = settings
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _place(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, o_r: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = o_r
	c.offset_bottom = ob
