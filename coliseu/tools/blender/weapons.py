# Gera os modelos 3D das armas do Coliseu no Blender e exporta em .glb.
# Uso: blender -b --python tools/blender/weapons.py -- <pasta_de_saida>
#
# Convenção: medidas em metros; o cabo fica na origem, onde a mão segura,
# e a lâmina/cabeça aponta para +Z (no Godot vira +Y).
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)


# ------------------------------------------------------------------ materiais
def material(name, color, metallic, roughness):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    # cores em sRGB; o Blender trabalha em linear
    b.inputs["Base Color"].default_value = (*[c ** 2.2 for c in color], 1.0)
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = roughness
    return m

MATS = {
    "aco": material("aco", (0.62, 0.63, 0.66), 0.15, 0.55),          # aço escurecido
    "fio": material("fio", (0.88, 0.9, 0.93), 0.2, 0.4),          # fio polido
    "ferro": material("ferro", (0.26, 0.26, 0.28), 0.3, 0.55),      # ferro negro
    "couro": material("couro", (0.48, 0.13, 0.09), 0.0, 0.75),      # couro vermelho-sangue
    "couro_escuro": material("couro_escuro", (0.2, 0.13, 0.09), 0.0, 0.8),
    "madeira": material("madeira", (0.46, 0.31, 0.19), 0.0, 0.8),
    "latao": material("latao", (0.8, 0.6, 0.26), 0.45, 0.4),
    "gema": material("gema", (0.7, 0.06, 0.06), 0.2, 0.2),
}


def new_obj(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def set_mats(ob, names):
    for n in names:
        ob.data.materials.append(MATS[n])


# ------------------------------------------------------------------ formas
def loft(name, stations, profile, mats, cap_top=True, cap_bottom=True, mat_of_face=None):
    """Extruda um perfil (lista de (x, y)) ao longo de Z.
    stations: lista de (z, escala_x, escala_y). Perfil é fechado."""
    bm = bmesh.new()
    rings = []
    for z, sx, sy in stations:
        ring = []
        for (x, y) in profile:
            ring.append(bm.verts.new((x * sx, y * sy, z)))
        rings.append(ring)
    n = len(profile)
    for r in range(len(rings) - 1):
        a, b = rings[r], rings[r + 1]
        for i in range(n):
            j = (i + 1) % n
            f = bm.faces.new((a[i], a[j], b[j], b[i]))
            f.material_index = mat_of_face(i) if mat_of_face else 0
            f.smooth = False
    def cap(ring, flip):
        # se o anel colapsou num ponto, não precisa tampar
        if (ring[0].co - ring[n // 2].co).length < 1e-5:
            return
        f = bm.faces.new(list(reversed(ring)) if flip else ring)
        f.material_index = mat_of_face(0) if mat_of_face else 0
    if cap_bottom:
        cap(rings[0], True)
    if cap_top:
        cap(rings[-1], False)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm)
    set_mats(ob, mats)
    return ob


def cylinder(name, mat, r1, r2, z0, z1, seg=10, smooth=True, rings=None):
    """Cilindro/tronco de cone ao longo de Z. rings: lista de (z, raio) extra."""
    prof = [(math.cos(2 * math.pi * i / seg), math.sin(2 * math.pi * i / seg)) for i in range(seg)]
    st = rings if rings else [(z0, r1), (z1, r2)]
    ob = loft(name, [(z, r, r) for z, r in st], prof, [mat])
    for p in ob.data.polygons:
        p.use_smooth = smooth
    return ob


def box(name, mat, size, pos, rot=(0, 0, 0), bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    ob = new_obj(name, bm)
    set_mats(ob, [mat])
    ob.location = pos
    ob.rotation_euler = rot
    if bevel > 0:
        md = ob.modifiers.new("b", "BEVEL")
        md.width = bevel
        md.segments = 1
    return ob


def wrap_grip(name, mat, r, z0, z1, turns):
    """Cabo com tiras de couro: anéis alternando raio."""
    rings = []
    steps = turns * 2
    for i in range(steps + 1):
        z = z0 + (z1 - z0) * i / steps
        rings.append((z, r * (1.0 if i % 2 == 0 else 1.12)))
    return cylinder(name, mat, r, r, z0, z1, seg=8, smooth=False, rings=rings)


def blade(name, length, base_w, z0, thick=0.0075, tip=0.16, taper=0.55, fuller=True, ricasso=0.0):
    """Lâmina reta com seção de losango achatado e fio claro."""
    w = 1.0
    # perfil: fio esquerdo, bisel, cava (fuller), ... (frente e verso)
    prof = [(-1.0, 0.0), (-0.72, 0.55), (-0.22, 0.75 if fuller else 1.0), (0.0, 0.62 if fuller else 1.0),
            (0.22, 0.75 if fuller else 1.0), (0.72, 0.55), (1.0, 0.0),
            (0.72, -0.55), (0.22, -0.75 if fuller else -1.0), (0.0, -0.62 if fuller else -1.0),
            (-0.22, -0.75 if fuller else -1.0), (-0.72, -0.55)]
    edge_faces = {0, 5, 6, 11}   # faces entre o fio e o bisel
    st = []
    if ricasso > 0:
        st.append((z0, base_w * 0.42, thick))
        st.append((z0 + ricasso, base_w * 0.42, thick))
        st.append((z0 + ricasso + 0.015, base_w * 0.5, thick))
    else:
        st.append((z0, base_w * 0.5, thick))
    body = length - tip
    for k in range(1, 6):
        t = k / 5
        st.append((z0 + ricasso + body * t, base_w * 0.5 * (1.0 - (1.0 - taper) * t), thick * (1.0 - 0.25 * t)))
    tw = st[-1][1]
    st.append((z0 + ricasso + body + tip * 0.6, tw * 0.55, thick * 0.6))
    st.append((z0 + ricasso + length, 0.0005, 0.0005))
    return loft(name, st, prof, ["aco", "fio"], mat_of_face=lambda i: 1 if i in edge_faces else 0)


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
        for md in list(o.modifiers):
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier=md.name)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return ob


def export(ob, fname):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, fname), export_format="GLB",
                              use_selection=True, export_yup=True, export_apply=True)
    bpy.data.objects.remove(ob)


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)


def guard(name, half_w, z, droop=0.03, thick=0.022, depth=0.03, mat="ferro"):
    """Guarda em cruz com as pontas caídas e engrossadas."""
    prof = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    bm = bmesh.new()
    # monta como um loft ao longo de X usando segmentos
    segs = 8
    rings = []
    for i in range(segs + 1):
        t = -1 + 2 * i / segs
        x = t * half_w
        zz = z - droop * (abs(t) ** 2)
        s = 1.0 + 0.5 * (abs(t) ** 6)   # pontas engrossadas
        ring = [bm.verts.new((x, py * depth * 0.5 * s, zz + pz * thick * 0.5 * s)) for (py, pz) in prof]
        rings.append(ring)
    for r in range(segs):
        a, b = rings[r], rings[r + 1]
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm)
    set_mats(ob, [mat])
    return ob


def pommel_wheel(name, r, z, mat="ferro"):
    ob = cylinder(name, mat, r, r, -0.012, 0.012, seg=10, smooth=False)
    ob.rotation_euler = (0, math.pi / 2, 0)
    ob.location = (0, 0, z)
    gem = cylinder(name + "_g", "gema", r * 0.45, r * 0.45, -0.014, 0.014, seg=8, smooth=False)
    gem.rotation_euler = (0, math.pi / 2, 0)
    gem.location = (0, 0, z)
    return [ob, gem]


def spike(name, mat, base_r, length, pos, direction, seg=6):
    ob = cylinder(name, mat, base_r, 0.0005, 0, length, seg=seg, smooth=False)
    d = Vector(direction).normalized()
    ob.rotation_mode = "QUATERNION"
    ob.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d)
    ob.location = pos
    return ob


def axe_head(name, w, h, beard, z, thick=0.02, back=0.05):
    """Cabeça de machado barbado: perfil 2D extrudado, com fio em bisel."""
    # contorno no plano XZ (x = distância do cabo, positivo = fio)
    pts = [(0.0, h * 0.28), (w * 0.35, h * 0.32), (w * 0.82, h * 0.62), (w, h * 0.5),
           (w * 1.04, 0.0), (w, -h * 0.5), (w * 0.86, -h * 0.5 - beard), (w * 0.62, -h * 0.5 - beard * 0.6),
           (w * 0.3, -h * 0.22), (0.0, -h * 0.26)]
    bm = bmesh.new()
    n = len(pts)
    # 3 camadas: frente, meio (fio fino), verso
    def layer(y, shrink):
        out = []
        for (x, zz) in pts:
            # perto do fio (x grande) fica mais fino
            k = min(1.0, max(0.0, x / w))
            yy = y * (1.0 - 0.85 * k ** 2)
            out.append(bm.verts.new((x, yy, zz + z)))
        return out
    f1 = layer(thick, 0)
    f2 = layer(-thick, 0)
    face_a = bm.faces.new(f1)
    face_b = bm.faces.new(list(reversed(f2)))
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((f1[i], f2[i], f2[j], f1[j]))
        # faces do fio ficam claras
        f.material_index = 1 if pts[i][0] > w * 0.8 and pts[j][0] > w * 0.8 else 0
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm)
    set_mats(ob, ["aco", "fio"])
    return ob


# ------------------------------------------------------------------ armas
def espada_longa():
    clear()
    parts = [blade("lamina", 0.8, 0.052, 0.075, ricasso=0.0)]
    parts.append(guard("guarda", 0.11, 0.068))
    parts.append(wrap_grip("cabo", "couro", 0.016, -0.065, 0.058, 5))
    parts += pommel_wheel("pomo", 0.03, -0.09)
    # langets (presilhas) da guarda
    parts.append(box("lang", "ferro", (0.03, 0.036, 0.03), (0, 0, 0.068), bevel=0.004))
    export(join(parts, "espada_longa"), "espada_longa.glb")


def montante():
    clear()
    parts = [blade("lamina", 1.12, 0.06, 0.09, ricasso=0.12, taper=0.5)]
    parts.append(guard("guarda", 0.19, 0.08, droop=0.045, thick=0.026, depth=0.034))
    # parierhaken (ganchos) no ricasso
    parts.append(spike("gancho_a", "ferro", 0.012, 0.04, (0.028, 0, 0.2), (1, 0, -0.6), seg=4))
    parts.append(spike("gancho_b", "ferro", 0.012, 0.04, (-0.028, 0, 0.2), (-1, 0, -0.6), seg=4))
    parts.append(wrap_grip("cabo", "couro", 0.018, -0.24, 0.07, 10))
    parts.append(box("anel", "ferro", (0.042, 0.042, 0.02), (0, 0, -0.09), bevel=0.005))
    parts.append(cylinder("pomo", "ferro", 0.03, 0.016, -0.3, -0.24, seg=8, smooth=False,
                          rings=[(-0.32, 0.012), (-0.3, 0.034), (-0.26, 0.03), (-0.24, 0.016)]))
    parts.append(spike("ponta_pomo", "ferro", 0.012, 0.025, (0, 0, -0.32), (0, 0, -1), seg=6))
    export(join(parts, "montante"), "montante.glb")


def machado_guerra():
    clear()
    parts = [cylinder("cabo", "madeira", 0.02, 0.018, -0.75, 0.62, seg=8, smooth=True)]
    parts.append(wrap_grip("empunhadura", "couro", 0.021, -0.15, 0.2, 6))
    parts.append(wrap_grip("empunhadura2", "couro", 0.021, -0.75, -0.55, 3))
    head = axe_head("cabeca", 0.27, 0.16, 0.12, 0.5, thick=0.022)
    parts.append(head)
    # alvado (encaixe) e espigão traseiro
    parts.append(box("alvado", "ferro", (0.06, 0.05, 0.13), (0, 0, 0.5), bevel=0.006))
    parts.append(spike("espigao", "ferro", 0.02, 0.11, (-0.03, 0, 0.5), (-1, 0, 0.15), seg=4))
    parts.append(spike("topo", "ferro", 0.018, 0.1, (0, 0, 0.6), (0, 0, 1), seg=4))
    # tiras de ferro (langets)
    parts.append(box("lang1", "ferro", (0.046, 0.01, 0.3), (0, 0.016, 0.38)))
    parts.append(box("lang2", "ferro", (0.046, 0.01, 0.3), (0, -0.016, 0.38)))
    parts.append(cylinder("ponteira", "ferro", 0.022, 0.016, -0.8, -0.74, seg=8, smooth=False))
    export(join(parts, "machado_guerra"), "machado_guerra.glb")


def machadinha():
    clear()
    parts = [cylinder("cabo", "madeira", 0.019, 0.016, -0.12, 0.5, seg=8, smooth=True)]
    parts.append(wrap_grip("empunhadura", "couro", 0.02, -0.11, 0.1, 5))
    parts.append(cylinder("pomo", "ferro", 0.024, 0.02, -0.16, -0.11, seg=8, smooth=False))
    parts.append(axe_head("cabeca", 0.17, 0.11, 0.08, 0.42, thick=0.018))
    parts.append(box("alvado", "ferro", (0.05, 0.044, 0.1), (0, 0, 0.42), bevel=0.005))
    parts.append(spike("espigao", "ferro", 0.016, 0.08, (-0.025, 0, 0.42), (-1, 0, -0.2), seg=4))
    export(join(parts, "machadinha"), "machadinha.glb")


def maca():
    clear()
    parts = [cylinder("haste", "ferro", 0.016, 0.016, 0.1, 0.52, seg=8, smooth=True)]
    parts.append(wrap_grip("empunhadura", "couro", 0.019, -0.1, 0.1, 6))
    parts.append(cylinder("pomo", "ferro", 0.03, 0.022, -0.14, -0.1, seg=8, smooth=False,
                          rings=[(-0.14, 0.018), (-0.125, 0.03), (-0.1, 0.022)]))
    parts.append(cylinder("colar", "ferro", 0.026, 0.026, 0.1, 0.13, seg=8, smooth=False))
    parts.append(cylinder("nucleo", "ferro", 0.03, 0.03, 0.46, 0.62, seg=8, smooth=False,
                          rings=[(0.44, 0.018), (0.48, 0.03), (0.6, 0.03), (0.64, 0.016)]))
    # flanges (aletas) da maça
    for i in range(7):
        a = 2 * math.pi * i / 7
        bm = bmesh.new()
        pts = [(0.02, 0.44), (0.05, 0.47), (0.075, 0.54), (0.07, 0.6), (0.04, 0.635), (0.02, 0.63)]
        f = [bm.verts.new((x, 0.006, z)) for x, z in pts]
        b = [bm.verts.new((x, -0.006, z)) for x, z in pts]
        bm.faces.new(f)
        bm.faces.new(list(reversed(b)))
        for k in range(len(pts)):
            j = (k + 1) % len(pts)
            bm.faces.new((f[k], b[k], b[j], f[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        ob = new_obj("flange%d" % i, bm)
        set_mats(ob, ["aco"])
        ob.rotation_euler = (0, 0, a)
        parts.append(ob)
    parts.append(spike("topo", "ferro", 0.014, 0.05, (0, 0, 0.635), (0, 0, 1), seg=5))
    export(join(parts, "maca"), "maca.glb")


def martelo():
    clear()
    parts = [cylinder("cabo", "madeira", 0.02, 0.018, -0.7, 0.62, seg=8, smooth=True)]
    parts.append(wrap_grip("empunhadura", "couro", 0.021, -0.1, 0.22, 6))
    parts.append(wrap_grip("empunhadura2", "couro", 0.021, -0.7, -0.5, 3))
    parts.append(box("alvado", "ferro", (0.05, 0.05, 0.16), (0, 0, 0.55), bevel=0.006))
    # cabeça de martelo com face estriada
    parts.append(box("martelo", "aco", (0.13, 0.055, 0.055), (0.07, 0, 0.56), bevel=0.008))
    for k in range(3):
        for m in range(3):
            parts.append(box("dente%d%d" % (k, m), "fio", (0.012, 0.014, 0.014),
                             (0.14, -0.018 + k * 0.018, 0.542 + m * 0.018)))
    # bico de corvo atrás
    parts.append(spike("bico", "aco", 0.026, 0.17, (-0.02, 0, 0.56), (-1, 0, -0.35), seg=4))
    parts.append(spike("topo", "aco", 0.02, 0.16, (0, 0, 0.62), (0, 0, 1), seg=4))
    parts.append(box("lang1", "ferro", (0.044, 0.01, 0.34), (0, 0.016, 0.4)))
    parts.append(box("lang2", "ferro", (0.044, 0.01, 0.34), (0, -0.016, 0.4)))
    parts.append(cylinder("ponteira", "ferro", 0.022, 0.012, -0.76, -0.69, seg=8, smooth=False))
    export(join(parts, "martelo"), "martelo.glb")


def manopla():
    """Manopla fechada em volta de um cabo vertical (eixo Z, raio ~0.02).
    Nós dos dedos para +Y (frente), costas da mão para +X, punho para -Y."""
    clear()
    parts = []
    # luva de couro (miolo do punho fechado)
    parts.append(box("luva", "couro_escuro", (0.066, 0.085, 0.084), (0.002, -0.012, 0), bevel=0.012))
    # 4 dedos: placas curvas na frente e na lateral (pontas voltando para a palma)
    for k in range(4):
        z = 0.03 - k * 0.0205
        parts.append(box("dedo_f%d" % k, "aco", (0.074, 0.026, 0.0185), (0.002, 0.034, z), bevel=0.005))
        parts.append(box("dedo_l%d" % k, "aco", (0.022, 0.044, 0.0175), (-0.032, 0.012, z), rot=(0, 0, 0.25), bevel=0.005))
        parts.append(box("unha%d" % k, "ferro", (0.016, 0.014, 0.012), (-0.03, -0.014, z)))
    # placa dos nós dos dedos (aresta saliente)
    parts.append(box("nos", "aco", (0.03, 0.022, 0.09), (0.028, 0.044, 0.0), rot=(0, 0, 0.6), bevel=0.006))
    # costas da mão: três lâminas sobrepostas, inclinadas para o punho
    for k in range(3):
        y = 0.022 - k * 0.026
        parts.append(box("lamina%d" % k, "aco", (0.014, 0.032, 0.094 - k * 0.002), (0.039 + k * 0.002, y, 0.0), rot=(0, 0, -0.12), bevel=0.004))
    # polegar por cima, cruzando o cabo
    parts.append(box("polegar1", "aco", (0.05, 0.026, 0.022), (0.01, 0.006, 0.053), rot=(0, 0.35, 0.3), bevel=0.006))
    parts.append(box("polegar2", "aco", (0.03, 0.022, 0.02), (-0.024, 0.02, 0.05), rot=(0, 0.15, 0.6), bevel=0.005))
    # ponta da manga presa à mão (o resto do antebraço é outro modelo)
    ob = cylinder("punho", "aco", 0, 0, 0, 0, seg=8, smooth=False,
                  rings=[(-0.02, 0.036), (-0.05, 0.04)])
    ob.rotation_euler = (-math.pi / 2, 0, 0)
    ob.location = (0.0, -0.01, -0.012)
    parts.append(ob)
    export(join(parts, "manopla"), "manopla.glb")


def antebraco():
    """Antebraço com manga de aço, de 0 (pulso) até +Y (cotovelo).
    No Godot aponta para -Z: basta um look_at para o cotovelo."""
    clear()
    parts = []
    def along_y(ob):
        ob.rotation_euler = (math.pi / 2, 0, 0)
        parts.append(ob)
    # cilindros são feitos ao longo de -Z; girando +90° em X, -Z vira +Y
    along_y(cylinder("manga", "aco", 0, 0, 0, 0, seg=8, smooth=False,
                     rings=[(0.0, 0.04), (-0.05, 0.045), (-0.1, 0.054), (-0.125, 0.058)]))
    along_y(cylinder("aro", "latao", 0.06, 0.06, -0.135, -0.123, seg=8, smooth=False))
    along_y(cylinder("couro", "couro_escuro", 0.05, 0.056, -0.4, -0.12, seg=8, smooth=False))
    for k in range(3):
        along_y(cylinder("brac%d" % k, "aco", 0.056, 0.059, -0.19 - k * 0.055, -0.16 - k * 0.055, seg=8, smooth=False))
    export(join(parts, "antebraco"), "antebraco.glb")


for fn in (espada_longa, montante, machado_guerra, machadinha, maca, martelo, manopla, antebraco):
    fn()
    print("ARMA", fn.__name__)
