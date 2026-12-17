class_name BlockMesh
extends RefCounted
## Junta várias caixas numa só malha com uma textura de pixels (atlas).
## Cada caixa é pintada pelo Painter, face por face.
##
## Entrada: lista de dicionários
##   size: Vector3, center: Vector3, basis: Basis (opcional),
##   style: Array (estilo do Painter e cores), slot: String,
##   skip: Array (faces a omitir, p. ex. ["front"] num capuz aberto)

const FACES := ["front", "back", "right", "left", "top", "bottom"]


static func build(entries: Array, px_per_m: float, o: Dictionary, rng: RandomNumberGenerator) -> MeshInstance3D:
	# 1) uma faixa de textura por caixa (as 6 faces lado a lado), empilhadas
	var strips := []
	var atlas_w := 0
	var atlas_h := 0
	for e in entries:
		var size: Vector3 = e["size"]
		var dims := {
			"front": Vector2(size.x, size.y), "back": Vector2(size.x, size.y),
			"right": Vector2(size.z, size.y), "left": Vector2(size.z, size.y),
			"top": Vector2(size.x, size.z), "bottom": Vector2(size.x, size.z),
		}
		var rects := {}
		var x := 0
		var h := 0
		for f in FACES:
			var px := Vector2i(maxi(2, roundi(dims[f].x * px_per_m)), maxi(2, roundi(dims[f].y * px_per_m)))
			rects[f] = Rect2i(x, atlas_h, px.x, px.y)
			x += px.x
			h = maxi(h, px.y)
		strips.append(rects)
		atlas_w = maxi(atlas_w, x)
		atlas_h += h
	var img := Image.create(maxi(atlas_w, 1), maxi(atlas_h, 1), false, Image.FORMAT_RGBA8)
	for i in entries.size():
		var e: Dictionary = entries[i]
		for f in FACES:
			Painter.paint(img, strips[i][f], f, String(e.get("slot", "")), e["style"], o, rng)

	# 2) geometria
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var iw := float(img.get_width())
	var ih := float(img.get_height())
	var open := false
	for i in entries.size():
		var e: Dictionary = entries[i]
		var size: Vector3 = e["size"]
		var center: Vector3 = e["center"]
		var bas: Basis = e.get("basis", Basis.IDENTITY)
		var skip: Array = e.get("skip", [])
		if skip.size() > 0:
			open = true
		var hx := size.x * 0.5
		var hy := size.y * 0.5
		var hz := size.z * 0.5
		# centro da face, direita, cima, meia-largura, meia-altura (vista de fora)
		var spec := {
			"front": [Vector3(0, 0, hz), Vector3.RIGHT, Vector3.UP, hx, hy],
			"back": [Vector3(0, 0, -hz), Vector3.LEFT, Vector3.UP, hx, hy],
			"right": [Vector3(hx, 0, 0), Vector3.FORWARD, Vector3.UP, hz, hy],
			"left": [Vector3(-hx, 0, 0), Vector3.BACK, Vector3.UP, hz, hy],
			"top": [Vector3(0, hy, 0), Vector3.RIGHT, Vector3.FORWARD, hx, hz],
			"bottom": [Vector3(0, -hy, 0), Vector3.RIGHT, Vector3.BACK, hx, hz],
		}
		for f in FACES:
			if f in skip:
				continue
			var s: Array = spec[f]
			var r: Vector3 = bas * (s[1] as Vector3)
			var u: Vector3 = bas * (s[2] as Vector3)
			var c: Vector3 = center + bas * (s[0] as Vector3)
			var a: float = s[3]
			var b: float = s[4]
			var n := r.cross(u).normalized()
			var rc: Rect2i = strips[i][f]
			var u0 := rc.position.x / iw
			var u1 := rc.end.x / iw
			var v0 := rc.position.y / ih
			var v1 := rc.end.y / ih
			var tl := c - r * a + u * b
			var tr := c + r * a + u * b
			var br := c + r * a - u * b
			var bl := c - r * a - u * b
			for tri in [[tl, Vector2(u0, v0)], [tr, Vector2(u1, v0)], [br, Vector2(u1, v1)],
					[tl, Vector2(u0, v0)], [br, Vector2(u1, v1)], [bl, Vector2(u0, v1)]]:
				st.set_normal(n)
				st.set_uv(tri[1])
				st.add_vertex(tri[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.85
	if open:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED   # capuz aberto: vê-se o lado de dentro
	mi.material_override = mat
	return mi


## Atalho para uma entrada.
static func box(size: Vector3, center: Vector3, style: Array, slot := "", bas := Basis.IDENTITY, skip := []) -> Dictionary:
	return {"size": size, "center": center, "style": style, "slot": slot, "basis": bas, "skip": skip}
