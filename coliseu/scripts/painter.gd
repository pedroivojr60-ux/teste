class_name Painter
extends RefCounted
## Pinta, pixel a pixel, as texturas dos corpos de blocos (estilo BattleBit):
## rosto, cabelo, armadura de placas, cota de malha, tabardo com cruz, couro...

static var _img: Image
static var _rc: Rect2i
static var _rng: RandomNumberGenerator


static func paint(img: Image, rc: Rect2i, face: String, slot: String, style: Array, o: Dictionary, rng: RandomNumberGenerator) -> void:
	_img = img
	_rc = rc
	_rng = rng
	var w := rc.size.x
	var h := rc.size.y
	var kind: String = style[0]
	var c1: Color = style[1] if style.size() > 1 else Color.WHITE
	var c2: Color = style[2] if style.size() > 2 else Color.WHITE
	var skin: Color = BlockyBody.SKIN[int(o.get("skin", 0))]
	var hair: Color = o.get("hair", Color8(60, 40, 30))
	match kind:
		"skin":
			_fill(skin, 0.03)
		"hair":
			_hair_fill(hair)
		"face":
			_face(face, skin, hair, o)
		"plate", "sabaton":
			_plate(face, c1)
		"gauntlet":
			_plate(face, c1)
			if face in ["front", "back"]:
				for x in range(1, w - 1, 3):
					_vline(x, h / 2, h - 1, c1.darkened(0.35))
		"mail":
			_mail(c1)
		"tabard":
			_tabard(face, c1, c2, o)
		"tabard_skirt":
			_fill(c1, 0.05)
			if face in ["front", "back"]:
				_vline(w / 2, h / 2, h - 1, c1.darkened(0.3))
			_rows(h - 3, h - 2, c2)
			_rows(0, 1, Color8(60, 40, 28))
		"jerkin":
			_fill(c1, 0.07)
			if face == "front":
				for y in range(2, h - 4, 3):
					_px(w / 2 - 1, y, c1.darkened(0.5))
					_px(w / 2 + 1, y + 1, c1.darkened(0.5))
				_rows(0, 1, c1.darkened(0.25))
			_belt(h)
		"pants", "cloth":
			_fill(c1, 0.06)
			if face == "front" and slot == "hips":
				_vline(w / 2, h / 2, h - 1, c1.darkened(0.3))
			if slot == "hips":
				_belt(h, 0)
		"leather", "glove":
			_fill(c1 if kind == "leather" else c1.darkened(0.1), 0.08)
			_rows(0, 0, c1.darkened(0.3))
			for x in range(0, w, 2):
				_px(x, h - 2, c1.darkened(0.35))
		"boot":
			_fill(c1, 0.07)
			_rows(0, 1, c1.lightened(0.18))
			if face == "bottom":
				_fill(Color8(28, 22, 18), 0.05)
			else:
				_rows(h - 2, h - 1, Color8(30, 24, 20))
		"sandal":
			_fill(skin, 0.03)
			for y in range(1, h - 2, 4):
				_rows(y, y, c1)
			if face == "bottom":
				_fill(c1.darkened(0.4), 0.05)
		"bare":
			_bare(face, skin, c1)
		"skirt":
			_fill(c1, 0.05)
			for x in range(0, w, 3):
				_vline(x, 2, h - 1, c1.darkened(0.45))
			_rows(0, 2, c2)
			for x in range(1, w, 4):
				_px(x, 1, Color8(220, 180, 90))
		"greave":
			_plate(face, c1)
			if face == "front":
				_vline(w / 2, 0, h - 1, c1.lightened(0.3))
		"wraps":
			_fill(c1, 0.05)
			for y in h:
				for x in w:
					if (x + y * 2) % 5 == 0:
						_px(x, y, c1.darkened(0.25))
		"fur":
			_fill(c1, 0.1)
			for i in w * h / 7:
				var x := _rng.randi_range(0, w - 1)
				var y := _rng.randi_range(0, h - 1)
				_vline(x, y, mini(h - 1, y + 2), c1.darkened(0.3))
		"vambrace":
			# braçal liso: aresta clara ao longo do braço, bordas e rebites
			_fill(c1, 0.03)
			if w >= h:
				_rows(0, 0, c1.darkened(0.3))
				_rows(h - 1, h - 1, c1.darkened(0.4))
				_rows(h / 2, h / 2, c1.lightened(0.28))
				for y in [2, h - 3]:
					_px(1, y, c1.lightened(0.45))
					_px(w - 2, y, c1.lightened(0.45))
			else:
				_vline(0, 0, h - 1, c1.darkened(0.3))
				_vline(w - 1, 0, h - 1, c1.darkened(0.4))
				_vline(w / 2, 0, h - 1, c1.lightened(0.28))
		# ---- armas
		"blade", "blade_tip":
			_fill(c1, 0.025)
			if face in ["front", "back"]:
				_vline(0, 0, h - 1, c1.lightened(0.4))
				_vline(w - 1, 0, h - 1, c1.lightened(0.4))
				if kind == "blade" and w >= 6:
					_vline(w / 2, h / 6, h - 1, c1.darkened(0.25))
					_vline(w / 2 - 1, h / 6, h - 1, c1.darkened(0.12))
				for y in range(0, h, 7):
					_px(_rng.randi_range(1, maxi(1, w - 2)), y, c1.lightened(0.25))
			elif face in ["right", "left"]:
				_fill(c1.lightened(0.3), 0.02)
			else:
				_fill(c1.darkened(0.1), 0.02)
		"edge":
			_fill(c1.lightened(0.3), 0.03)
		"metal":
			_fill(c1, 0.05)
			_rows(0, 0, c1.lightened(0.3))
			_rows(h - 1, h - 1, c1.darkened(0.35))
			if w > 3:
				_vline(0, 0, h - 1, c1.lightened(0.15))
				_vline(w - 1, 0, h - 1, c1.darkened(0.25))
		"gem":
			_fill(c1, 0.05)
			_px(0, 0, c1.lightened(0.6))
			_rows(h - 1, h - 1, c1.darkened(0.4))
		"grip":
			_fill(c1, 0.04)
			for y in h:
				for x in w:
					if (x + y) % 4 == 0:
						_px(x, y, c1.darkened(0.4))
					elif (x + y) % 4 == 1:
						_px(x, y, c1.lightened(0.15))
		"wood":
			_fill(c1, 0.04)
			for x in w:
				if _rng.randf() < 0.35:
					_vline(x, 0, h - 1, c1.darkened(0.2))
			for i in h / 12:
				_px(_rng.randi_range(0, w - 1), _rng.randi_range(0, h - 1), c1.darkened(0.45))
		# ---- capacetes
		"great_helm":
			_plate(face, c1)
			if face == "front":
				var ey := int(h * 0.36)
				for y in [ey, ey + 1]:
					for x in range(int(w * 0.12), int(w * 0.88)):
						_px(x, y, Color8(14, 12, 14))
				_vline(w / 2, 0, h - 1, c1.lightened(0.25))
				for y in range(ey + 4, h - 3, 2):
					for x in range(w / 2 + 2, w - 3, 2):
						_px(x, y, Color8(20, 18, 20))
		"great_helm_band":
			_fill(c1.darkened(0.25), 0.03)
			for x in range(1, w, 4):
				_px(x, 0, c1.lightened(0.3))
		"nasal", "nasal_nose", "gladiator", "gladiator_brim":
			_plate(face, c1 if not kind.ends_with("_brim") else c1.darkened(0.15))
			if kind == "nasal" or kind == "gladiator":
				_rows(h - 1, h - 1, c1.darkened(0.35))
				for x in range(1, w, 4):
					_px(x, h - 2, c1.lightened(0.35))
		"great_helm_ridge", "gladiator_cheek":
			_plate(face, c1.lightened(0.08) if kind.ends_with("ridge") else c1)
			if kind == "gladiator_cheek" and face in ["right", "left"]:
				for y in range(2, h - 2, 3):
					_px(w / 2, y, c1.lightened(0.4))
		"tabard_flap":
			_fill(c1, 0.05)
			if face in ["front", "back"]:
				_vline(w / 2, 0, h - 1, c2)
				_vline(w / 2 - 1, 0, h - 1, c2)
				_rows(h - 2, h - 1, c1.darkened(0.3))
		"gladiator_crest":
			_fill(Color8(170, 30, 28), 0.15)
			for x in w:
				if _rng.randf() < 0.4:
					_vline(x, 0, h - 1, Color8(120, 18, 18))
		"coif":
			_mail(c1)
		"hood":
			_fill(c1, 0.06)
			if face in ["right", "left"]:
				_vline(w / 2, 0, h - 1, c1.darkened(0.25))
		"exec_hood":
			_fill(c1, 0.05)
			if face == "front":
				var ey := int(h * 0.42)
				for y in [ey, ey + 1]:
					for x in range(int(w * 0.22), int(w * 0.38)):
						_px(x, y, Color8(8, 6, 6))
					for x in range(int(w * 0.62), int(w * 0.78)):
						_px(x, y, Color8(8, 6, 6))
		_:
			_fill(c1, 0.05)
	_shade(face)


# ---------------------------------------------------------------- partes

static func _face(face: String, skin: Color, hair: Color, o: Dictionary) -> void:
	var w := _rc.size.x
	var h := _rc.size.y
	_fill(skin, 0.025)
	var long_hair: bool = o.get("long_hair", false)
	match face:
		"top":
			_hair_fill(hair)
			return
		"back":
			for y in int(h * (1.0 if long_hair else 0.62)):
				_hair_row(y, hair)
		"right", "left":
			for y in int(h * (0.7 if long_hair else 0.32)):
				_hair_row(y, hair)
			# orelha
			var ex := w / 2 if face == "right" else w / 2 - 1
			_vline(ex, int(h * 0.42), int(h * 0.58), skin.darkened(0.15))
		"front":
			_hair_row(0, hair)
			_hair_row(1, hair)
			if long_hair:
				_vline(0, 0, int(h * 0.6), hair)
				_vline(w - 1, 0, int(h * 0.6), hair)
			var eye_y := int(h * 0.44)
			var ex1 := int(w * 0.24)
			var ex2 := w - ex1 - 3
			var eye: Color = o.get("eyes", Color8(60, 90, 160))
			for ex in [ex1, ex2]:
				_px(ex, eye_y, Color8(240, 236, 230))
				_px(ex + 1, eye_y, eye)
				_px(ex + 2, eye_y, Color8(240, 236, 230))
				_px(ex + 1, eye_y + 1, skin.darkened(0.12))
				for k in 3:
					_px(ex + k, eye_y - 2, hair.darkened(0.2))
			# nariz e boca
			_px(w / 2, eye_y + 2, skin.darkened(0.15))
			_px(w / 2 - 1, eye_y + 3, skin.darkened(0.2))
			_px(w / 2, eye_y + 3, skin.darkened(0.2))
			var my := int(h * 0.74)
			for x in range(w / 2 - 2, w / 2 + 2):
				_px(x, my, Color8(120, 50, 44))
			var beard = o.get("beard", false)
			if beard is bool:
				beard = "full" if beard else ""
			match beard:
				"full":
					for y in range(eye_y + 3, h):
						for x in w:
							var edge := y > my - 2 or x < 3 or x > w - 4
							if edge and not (y == my and absi(x - w / 2) <= 2):
								_px(x, y, hair.darkened(_rng.randf() * 0.15))
				"goatee":
					for x in range(w / 2 - 3, w / 2 + 3):
						_px(x, my - 1, hair.darkened(0.1))
					for y in range(my + 1, h):
						for x in range(w / 2 - 2, w / 2 + 2):
							_px(x, y, hair.darkened(_rng.randf() * 0.15))
				"mustache":
					for x in range(w / 2 - 3, w / 2 + 3):
						_px(x, my - 1, hair.darkened(0.1))
					_px(w / 2 - 3, my, hair.darkened(0.1))
					_px(w / 2 + 2, my, hair.darkened(0.1))
				"stubble":
					for y in range(my - 1, h):
						for x in range(2, w - 2):
							if _rng.randf() < 0.45 and not (y == my and absi(x - w / 2) <= 2):
								_px(x, y, skin.lerp(hair, 0.45))
			var scar: int = o.get("scar", 0)
			if scar != 0:
				# cicatriz diagonal sobre um olho
				var sx := ex1 if scar < 0 else ex2
				for k in 5:
					_px(sx + k - 1, eye_y - 3 + k, skin.darkened(0.3).lerp(Color8(150, 70, 60), 0.4))
			if o.has("mask"):
				var mc: Color = o["mask"]
				for y in range(eye_y + 2, h):
					for x in w:
						_px(x, y, mc.darkened(_rng.randf() * 0.1))


static func _plate(face: String, c: Color) -> void:
	var w := _rc.size.x
	var h := _rc.size.y
	_fill(c, 0.035)
	if face == "bottom":
		_fill(c.darkened(0.2), 0.03)
	elif face == "top" and w <= h * 2 and h <= w * 2:
		_fill(c.lightened(0.12), 0.03)
		return
	# lâminas sobrepostas cruzando a peça (no sentido do comprimento)
	if w > h * 2:
		_vline(0, 0, h - 1, c.lightened(0.3))
		_vline(w - 1, 0, h - 1, c.darkened(0.35))
		for x in range(8, w - 3, 8):
			_vline(x, 0, h - 1, c.darkened(0.3))
			_vline(x + 1, 0, h - 1, c.lightened(0.18))
		for x in range(4, w - 2, 8):
			_px(x, 1, c.darkened(0.45))
			_px(x, h - 2, c.darkened(0.45))
		return
	_rows(0, 0, c.lightened(0.3))
	_rows(h - 1, h - 1, c.darkened(0.35))
	if h > 12:
		for y in range(7, h - 3, 7):
			_rows(y, y, c.darkened(0.3))
			_rows(y + 1, y + 1, c.lightened(0.18))
	# rebites
	if w > 5 and h > 5:
		for p in [Vector2i(1, 2), Vector2i(w - 2, 2), Vector2i(1, h - 3), Vector2i(w - 2, h - 3)]:
			_px(p.x, p.y, c.darkened(0.45))


static func _mail(c: Color) -> void:
	var w := _rc.size.x
	var h := _rc.size.y
	for y in h:
		for x in w:
			var k := c
			if (x + (y % 2)) % 2 == 0:
				k = c.darkened(0.35)
			elif y % 2 == 0:
				k = c.lightened(0.12)
			_px(x, y, k.darkened(_rng.randf() * 0.08))


static func _tabard(face: String, cloth: Color, emblem: Color, o: Dictionary) -> void:
	var w := _rc.size.x
	var h := _rc.size.y
	if face == "top":
		_mail(Color8(150, 154, 160))
		return
	_fill(cloth, 0.045)
	if face == "front" or face == "back":
		# cruz
		var cx := w / 2
		var bw := maxi(2, int(w * 0.09))
		for y in range(int(h * 0.12), int(h * 0.78)):
			for x in range(cx - bw, cx + bw):
				_px(x, y, emblem.darkened(_rng.randf() * 0.06))
		var cy := int(h * 0.32)
		for y in range(cy - bw, cy + bw):
			for x in range(int(w * 0.22), int(w * 0.78)):
				_px(x, y, emblem.darkened(_rng.randf() * 0.06))
		if face == "front":
			for x in range(cx - 3, cx + 3):
				_px(x, 0, Color8(150, 154, 160))
				_px(x, 1, Color8(110, 114, 120))
	else:
		# lateral: cota de malha aparecendo por baixo do tabardo (axilas)
		for y in int(h * 0.3):
			for x in w:
				_px(x, y, Color8(150, 154, 160).darkened(0.35 if (x + y) % 2 == 0 else 0.0))
	_belt(h)


static func _bare(face: String, skin: Color, strap: Color) -> void:
	var w := _rc.size.x
	var h := _rc.size.y
	_fill(skin, 0.03)
	if face == "front":
		var py := int(h * 0.36)
		for x in range(2, w / 2 - 1):
			_px(x, py, skin.darkened(0.14))
		for x in range(w / 2 + 1, w - 2):
			_px(x, py, skin.darkened(0.14))
		_vline(w / 2, py + 3, int(h * 0.82), skin.darkened(0.1))
		for y in [int(h * 0.5), int(h * 0.62)]:
			_px(w / 2 - 2, y, skin.darkened(0.1))
			_px(w / 2 + 2, y, skin.darkened(0.1))
	if face == "front" or face == "back":
		# alça em diagonal (ombro esquerdo até o quadril direito)
		for y in int(h * 0.85):
			var x := int(lerpf(w * 0.2, w * 0.8, float(y) / (h * 0.85)))
			if face == "back":
				x = w - 1 - x
			for k in 3:
				_px(x + k - 1, y, strap.darkened(0.08 * k))
	_belt(h)


static func _belt(h: int, from_bottom := 3) -> void:
	var w := _rc.size.x
	var y0 := h - 1 - from_bottom - 1 if from_bottom > 0 else 0
	for y in [y0, y0 + 1]:
		for x in w:
			_px(x, y, Color8(64, 42, 28).darkened(_rng.randf() * 0.1))
	if _rc.size.x > 6:
		_px(w / 2, y0, Color8(220, 180, 80))
		_px(w / 2, y0 + 1, Color8(180, 140, 60))


static func _hair_fill(hair: Color) -> void:
	for y in _rc.size.y:
		_hair_row(y, hair)


static func _hair_row(y: int, hair: Color) -> void:
	for x in _rc.size.x:
		var k := hair
		if (x * 7 + y * 3) % 5 == 0:
			k = hair.darkened(0.2)
		elif (x * 3 + y) % 7 == 0:
			k = hair.lightened(0.12)
		_px(x, y, k)


# ---------------------------------------------------------------- pixels

## Preenche com variação suave: manchas de 2x2 pixels + um pouco de grão,
## para o pano/metal não parecer cascalho.
static func _fill(c: Color, noise: float) -> void:
	var cells := {}
	for y in _rc.size.y:
		for x in _rc.size.x:
			var key := Vector2i(x >> 1, y >> 1)
			if not cells.has(key):
				cells[key] = _rng.randf_range(-noise, noise) * 0.6
			var n: float = cells[key] + _rng.randf_range(-noise, noise) * 0.2
			_px(x, y, Color(c.r + n, c.g + n, c.b + n))


static func _rows(y0: int, y1: int, c: Color) -> void:
	for y in range(maxi(0, y0), mini(_rc.size.y, y1 + 1)):
		for x in _rc.size.x:
			_px(x, y, c.darkened(_rng.randf() * 0.05))


static func _vline(x: int, y0: int, y1: int, c: Color) -> void:
	for y in range(maxi(0, y0), mini(_rc.size.y, y1 + 1)):
		_px(x, y, c)


static func _px(x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= _rc.size.x or y >= _rc.size.y:
		return
	c.a = 1.0
	_img.set_pixel(_rc.position.x + x, _rc.position.y + y, c.clamp())


## Sombreado "assado": um pouco mais escuro embaixo, como nos jogos de blocos.
static func _shade(face: String) -> void:
	if face == "top":
		return
	var h := _rc.size.y
	var base := 0.0 if face != "bottom" else 0.25
	for y in h:
		var k := base + 0.12 * float(y) / maxf(1.0, h - 1)
		for x in _rc.size.x:
			var p := _rc.position + Vector2i(x, y)
			_img.set_pixel(p.x, p.y, _img.get_pixel(p.x, p.y).darkened(k))
