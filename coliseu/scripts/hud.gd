class_name Hud
extends CanvasLayer
## Interface: barras de vida/vigor, mira, avisos, menu inicial,
## pausa e tela de derrota. Tudo montado por código.

signal start_requested(weapon_index: int)
signal resume_requested
signal restart_requested
signal quit_requested

const CONTROLS := """[b]Controles[/b]
WASD  mover     Shift  correr     Espaço  pular
Botão esquerdo  corte horizontal
Roda p/ cima ou E  golpe por cima
Roda p/ baixo ou R  estocada
Botão direito  defender (na hora certa = APARAR)
Q  finta     F  chute (quebra defesa)
1-6  trocar arma     Esc  pausa"""

var game_ui: Control
var hp_fill: ColorRect
var hp_ghost: ColorRect
var st_fill: ColorRect
var wave_label: Label
var score_label: Label
var weapon_label: Label
var message_label: Label
var sub_message_label: Label
var crosshair: Label
var vignette: ColorRect
var hint_label: Label

var menu: Control
var pause_menu: Control
var death_menu: Control
var death_text: Label
var weapon_buttons: Array[Button] = []
var weapon_desc: Label
var chosen_weapon := 0

var _msg_time := 0.0
var _hit_flash := 0.0
var _damage_flash := 0.0
var _ghost_ratio := 1.0

const BAR_W := 320.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_game_ui()
	_build_menu()
	_build_pause()
	_build_death()
	show_menu()


# ---------------------------------------------------------------- Montagem

func _place(c: Control, preset: Control.LayoutPreset, offset: Vector2, size: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + size.x
	c.offset_bottom = offset.y + size.y


func _label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", maxi(4, size / 6))
	return l


func _bar(parent: Control, pos: Vector2, color: Color, height: float) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.position = pos
	bg.size = Vector2(BAR_W + 6, height + 6)
	parent.add_child(bg)
	var fill := ColorRect.new()
	fill.color = color
	fill.position = Vector2(3, 3)
	fill.size = Vector2(BAR_W, height)
	bg.add_child(fill)
	return fill


func _build_game_ui() -> void:
	game_ui = Control.new()
	game_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	game_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(game_ui)

	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.color = Color(0.6, 0, 0, 0)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_ui.add_child(vignette)

	var bottom := Control.new()
	_place(bottom, Control.PRESET_BOTTOM_LEFT, Vector2(30, -110), Vector2.ZERO)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_ui.add_child(bottom)
	bottom.add_child(_label("VIDA", 18, Color(1, 0.85, 0.8)))
	hp_ghost = _bar(bottom, Vector2(0, 24), Color(1, 0.9, 0.6), 22)
	hp_fill = ColorRect.new()
	hp_fill.color = Color(0.6, 0.05, 0.06)
	hp_fill.size = Vector2(BAR_W, 22)
	hp_ghost.add_child(hp_fill)
	var stl := _label("VIGOR", 16, Color(0.85, 0.95, 0.8))
	stl.position = Vector2(0, 54)
	bottom.add_child(stl)
	st_fill = _bar(bottom, Vector2(0, 76), Color(0.7, 0.62, 0.45), 12)

	weapon_label = _label("", 22, Color(0.85, 0.78, 0.68))
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(weapon_label, Control.PRESET_BOTTOM_RIGHT, Vector2(-430, -80), Vector2(400, 60))
	game_ui.add_child(weapon_label)

	wave_label = _label("", 34, Color(0.85, 0.78, 0.68))
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(wave_label, Control.PRESET_CENTER_TOP, Vector2(-300, 16), Vector2(600, 40))
	game_ui.add_child(wave_label)
	score_label = _label("", 20)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(score_label, Control.PRESET_CENTER_TOP, Vector2(-300, 60), Vector2(600, 30))
	game_ui.add_child(score_label)

	crosshair = _label("·", 40)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(crosshair, Control.PRESET_CENTER, Vector2(-30, -30), Vector2(60, 60))
	game_ui.add_child(crosshair)

	message_label = _label("", 64, Color(0.85, 0.15, 0.12))
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(message_label, Control.PRESET_CENTER, Vector2(-500, -230), Vector2(1000, 80))
	game_ui.add_child(message_label)
	sub_message_label = _label("", 26)
	sub_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(sub_message_label, Control.PRESET_CENTER, Vector2(-500, -150), Vector2(1000, 40))
	game_ui.add_child(sub_message_label)

	hint_label = _label("", 24, Color(1, 1, 1, 0.9))
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(hint_label, Control.PRESET_CENTER, Vector2(-300, 60), Vector2(600, 40))
	game_ui.add_child(hint_label)


func _panel(min_size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.03, 0.05, 0.9)
	sb.border_color = Color(0.42, 0.06, 0.07)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(28)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = min_size
	return p


func _button(text: String, size := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(0, size * 1.9)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.11, 0.08, 0.1)
	normal.set_corner_radius_all(4)
	normal.set_content_margin_all(8)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.32, 0.05, 0.06)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.5, 0.07, 0.08)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_color_override("font_color", Color(0.86, 0.8, 0.7))
	return b


func _build_menu() -> void:
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	var p := _panel(Vector2(620, 0))
	_place(p, Control.PRESET_CENTER_LEFT, Vector2(60, -400), Vector2.ZERO)
	menu.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var title := _label("COLISEU", 84, Color(0.82, 0.76, 0.66))
	title.add_theme_color_override("font_outline_color", Color(0.35, 0.02, 0.03))
	title.add_theme_constant_override("outline_size", 18)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := _label("Sangue e aço sob o sol da arena", 22, Color(0.85, 0.75, 0.6))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	v.add_child(_label("Escolha sua arma:", 22, Color(0.85, 0.78, 0.68)))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for i in Weapons.count():
		var w := Weapons.get_weapon(i)
		var b := _button("%d. %s" % [i + 1, w["name"]], 20)
		b.custom_minimum_size.x = 275
		b.toggle_mode = true
		b.pressed.connect(_choose_weapon.bind(i))
		grid.add_child(b)
		weapon_buttons.append(b)
	weapon_desc = _label("", 18, Color(0.85, 0.8, 0.7))
	weapon_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	weapon_desc.custom_minimum_size = Vector2(560, 50)
	v.add_child(weapon_desc)
	var start := _button("LUTAR!", 34)
	start.pressed.connect(func(): start_requested.emit(chosen_weapon))
	v.add_child(start)
	var ctrl := RichTextLabel.new()
	ctrl.bbcode_enabled = true
	ctrl.fit_content = true
	ctrl.text = CONTROLS
	ctrl.add_theme_font_size_override("normal_font_size", 16)
	ctrl.add_theme_font_size_override("bold_font_size", 18)
	ctrl.add_theme_color_override("default_color", Color(0.85, 0.8, 0.72))
	v.add_child(ctrl)
	_choose_weapon(Game.selected_weapon)


func _choose_weapon(i: int) -> void:
	chosen_weapon = i
	for j in weapon_buttons.size():
		weapon_buttons[j].button_pressed = j == i
	var w := Weapons.get_weapon(i)
	weapon_desc.text = "%s — %s\nDano: corte %d · por cima %d · estocada %d   Alcance: %.1f m" % [
		w["name"], w["desc"], w["dmg"][0], w["dmg"][1], w["dmg"][2], w["reach"]]


func _centered_panel(parent: Control) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.5)
	parent.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var p := _panel(Vector2(460, 0))
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	return v


func _build_pause() -> void:
	pause_menu = Control.new()
	pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(pause_menu)
	var v := _centered_panel(pause_menu)
	var t := _label("PAUSA", 48, Color(0.82, 0.76, 0.66))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var resume := _button("Continuar")
	resume.pressed.connect(func(): resume_requested.emit())
	v.add_child(resume)
	var restart := _button("Recomeçar")
	restart.pressed.connect(func(): restart_requested.emit())
	v.add_child(restart)
	var quit := _button("Sair do jogo")
	quit.pressed.connect(func(): quit_requested.emit())
	v.add_child(quit)
	var ctrl := _label(CONTROLS.replace("[b]", "").replace("[/b]", ""), 15, Color(0.85, 0.8, 0.72))
	v.add_child(ctrl)


func _build_death() -> void:
	death_menu = Control.new()
	death_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(death_menu)
	var v := _centered_panel(death_menu)
	var t := _label("VOCÊ CAIU", 56, Color(0.75, 0.08, 0.08))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	death_text = _label("", 24)
	death_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(death_text)
	var again := _button("Lutar de novo")
	again.pressed.connect(func(): restart_requested.emit())
	v.add_child(again)
	var quit := _button("Sair do jogo")
	quit.pressed.connect(func(): quit_requested.emit())
	v.add_child(quit)


# ---------------------------------------------------------------- Telas

func show_menu() -> void:
	menu.visible = true
	game_ui.visible = false
	pause_menu.visible = false
	death_menu.visible = false


func show_game() -> void:
	menu.visible = false
	game_ui.visible = true
	pause_menu.visible = false
	death_menu.visible = false


func show_pause(on: bool) -> void:
	pause_menu.visible = on


func show_death(wave: int, kills: int, score: int) -> void:
	death_menu.visible = true
	death_text.text = "Chegou à onda %d\nAbates: %d   ·   Pontos: %d" % [wave, kills, score]


# ---------------------------------------------------------------- Jogo

func announce(text: String, sub := "", duration := 2.5) -> void:
	message_label.text = text
	sub_message_label.text = sub
	_msg_time = duration


func flash_hit() -> void:
	_hit_flash = 0.25


func flash_damage(amount: float) -> void:
	_damage_flash = minf(0.6, _damage_flash + amount / 80.0)


func set_hint(text: String) -> void:
	hint_label.text = text


func set_wave(wave: int, enemies: int, kills: int, score: int) -> void:
	wave_label.text = "ONDA %d" % wave if wave > 0 else ""
	score_label.text = "Inimigos: %d   ·   Abates: %d   ·   Pontos: %d" % [enemies, kills, score]


func _process(delta: float) -> void:
	var p := Game.player as Fighter
	if p and is_instance_valid(p):
		var hr := clampf(p.health / p.max_health, 0.0, 1.0)
		hp_fill.size.x = BAR_W * hr
		_ghost_ratio = move_toward(_ghost_ratio, hr, delta * 0.4) if _ghost_ratio > hr else hr
		hp_ghost.size.x = BAR_W * _ghost_ratio
		st_fill.size.x = BAR_W * clampf(p.stamina / p.max_stamina, 0.0, 1.0)
		st_fill.color = Color(0.7, 0.62, 0.45) if p.stamina > 20.0 else Color(0.9, 0.35, 0.2)
		var w := p.weapon
		var status := ""
		if p.blocking:
			status = "DEFENDENDO" + (" (aparar!)" if p.parry_available and p.block_time <= Fighter.PARRY_WINDOW else "")
		elif p.riposte_timer > 0.0:
			status = "CONTRA-ATAQUE!"
		weapon_label.text = "%s\n%s" % [w.get("name", ""), status]

	_msg_time -= delta
	var a := clampf(_msg_time / 0.5, 0.0, 1.0)
	message_label.modulate.a = a
	sub_message_label.modulate.a = a

	_hit_flash = maxf(0.0, _hit_flash - delta)
	crosshair.text = "×" if _hit_flash > 0.0 else "·"
	crosshair.add_theme_color_override("font_color", Color(1, 0.3, 0.25) if _hit_flash > 0.0 else Color.WHITE)
	_damage_flash = maxf(0.0, _damage_flash - delta * 0.8)
	vignette.color.a = _damage_flash * 0.5
