# Modela o coliseu (estilo low-poly, cores lisas) e exporta em .glb.
# Uso: blender -b --factory-startup --python tools/blender/coliseu.py -- <arquivo.glb>
#
# As medidas batem com scripts/arena.gd (raio da arena, degraus etc.).
import bpy, bmesh, math, random, sys
from mathutils import Vector, Matrix

OUT = sys.argv[sys.argv.index("--") + 1]
random.seed(11)

R = 22.0            # raio da arena (areia)
WALL_H = 4.5        # altura do muro do pódio
WALL_T = 1.2
ROWS = 10           # fileiras da arquibancada
ROW_RISE = 0.75
ROW_DEPTH = 1.05
CAVEA_R0 = R + WALL_T + 0.6
CAVEA_Z0 = WALL_H + 0.3
CAVEA_R1 = CAVEA_R0 + ROWS * ROW_DEPTH
CAVEA_Z1 = CAVEA_Z0 + ROWS * ROW_RISE
OUTER_R = CAVEA_R1 + 0.2
GATES = [0.0, 90.0, 180.0, 270.0]  # graus; 180 = camarote do imperador
GATE_W = 3.4
GATE_H = 3.8
SEG = 96            # resolução dos anéis


# ------------------------------------------------------------------ materiais
def mat(name, color, rough=0.85):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    # as cores aqui estão em sRGB (como num editor de imagem); o Blender usa linear
    b.inputs["Base Color"].default_value = (*[c ** 2.2 for c in color], 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = 0.0
    return m

M = {
    "pedra": mat("pedra", (0.74, 0.66, 0.54)),
    "pedra_escura": mat("pedra_escura", (0.56, 0.5, 0.42)),
    "pedra_clara": mat("pedra_clara", (0.84, 0.78, 0.67)),
    "degrau": mat("degrau", (0.68, 0.61, 0.5)),
    "areia": mat("areia", (0.83, 0.69, 0.48), 0.95),
    "madeira": mat("madeira", (0.42, 0.27, 0.16)),
    "ferro": mat("ferro", (0.16, 0.16, 0.18), 0.6),
    "vermelho": mat("vermelho", (0.62, 0.1, 0.08)),
    "creme": mat("creme", (0.9, 0.84, 0.7)),
    "telha": mat("telha", (0.62, 0.3, 0.19)),
    "escuro": mat("escuro", (0.05, 0.045, 0.04), 1.0),
    "grama": mat("grama", (0.42, 0.5, 0.25), 1.0),
    "terra": mat("terra", (0.55, 0.45, 0.32), 1.0),
    "ouro": mat("ouro", (0.85, 0.62, 0.22), 0.4),
}
MAT_LIST = list(M.keys())

# todo o coliseu vai para um bmesh por material (fica leve no jogo)
BM = {k: bmesh.new() for k in M}


def add_quad(bm, pts):
    vs = [bm.verts.new(p) for p in pts]
    return bm.faces.new(vs)


def ring_prism(m, r0, r1, z0, z1, a0=0.0, a1=360.0, seg=None, skip=None, top=True, bottom=False,
               inner=True, outer=True, ends=True):
    """Anel (ou trecho de anel) com seção retangular. Ângulos em graus.
    skip(a_mid) -> True pula aquele pedaço (usado nos portões)."""
    bm = BM[m]
    span = a1 - a0
    n = seg or max(4, int(SEG * span / 360.0))
    for i in range(n):
        aa = math.radians(a0 + span * i / n)
        ab = math.radians(a0 + span * (i + 1) / n)
        mid = math.degrees((aa + ab) * 0.5)
        if skip and skip(mid):
            continue
        def p(r, a, z):
            return Vector((math.sin(a) * r, math.cos(a) * r, z))
        if top:
            add_quad(bm, [p(r0, aa, z1), p(r1, aa, z1), p(r1, ab, z1), p(r0, ab, z1)])
        if bottom:
            add_quad(bm, [p(r0, aa, z0), p(r0, ab, z0), p(r1, ab, z0), p(r1, aa, z0)])
        if inner:
            add_quad(bm, [p(r0, aa, z0), p(r0, aa, z1), p(r0, ab, z1), p(r0, ab, z0)])
        if outer:
            add_quad(bm, [p(r1, aa, z0), p(r1, ab, z0), p(r1, ab, z1), p(r1, aa, z1)])
        if ends and skip:
            # tampa as laterais junto a um pedaço pulado
            prev_mid = math.degrees(aa - (ab - aa) * 0.5)
            next_mid = math.degrees(ab + (ab - aa) * 0.5)
            if skip(prev_mid):
                add_quad(bm, [p(r0, aa, z0), p(r1, aa, z0), p(r1, aa, z1), p(r0, aa, z1)])
            if skip(next_mid):
                add_quad(bm, [p(r0, ab, z0), p(r0, ab, z1), p(r1, ab, z1), p(r1, ab, z0)])


def box(m, size, pos, rot_z=0.0, rot=None):
    """Caixa; rot_z em graus em torno do centro do coliseu (Z)."""
    bm = BM[m]
    sx, sy, sz = [s * 0.5 for s in size]
    corners = [Vector((x, y, z)) for x in (-sx, sx) for y in (-sy, sy) for z in (-sz, sz)]
    mtx = Matrix.Rotation(math.radians(rot_z), 4, "Z") @ Matrix.Translation(pos)
    if rot is not None:
        mtx = mtx @ rot
    v = [bm.verts.new(mtx @ c) for c in corners]
    # índices: x*4 + y*2 + z
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    for f in faces:
        bm.faces.new([v[i] for i in f])


def cyl(m, r, h, pos, seg=8, r_top=None, rot_z=0.0, cap=True):
    bm = BM[m]
    rt = r if r_top is None else r_top
    mtx = Matrix.Rotation(math.radians(rot_z), 4, "Z") @ Matrix.Translation(pos)
    bot = [bm.verts.new(mtx @ Vector((math.cos(2 * math.pi * i / seg) * r, math.sin(2 * math.pi * i / seg) * r, 0))) for i in range(seg)]
    if rt > 0.0005:
        top = [bm.verts.new(mtx @ Vector((math.cos(2 * math.pi * i / seg) * rt, math.sin(2 * math.pi * i / seg) * rt, h))) for i in range(seg)]
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((bot[i], bot[j], top[j], top[i]))
        if cap:
            bm.faces.new(top)
    else:
        tip = bm.verts.new(mtx @ Vector((0, 0, h)))
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((bot[i], bot[j], tip))
    if cap:
        bm.faces.new(list(reversed(bot)))


def arch_wall(m, width, height, thick, open_w, open_h, pos, rot_z, m_frame=None, seg=8):
    """Parede retangular com abertura em arco (meia-lua no topo), centrada em pos,
    voltada para o centro do coliseu (normal radial). Gera frente, verso e o
    intradorso do arco."""
    bm = BM[m]
    mtx = Matrix.Rotation(math.radians(rot_z), 4, "Z") @ Matrix.Translation(pos)
    hw = width * 0.5
    ow = open_w * 0.5
    spring = open_h - ow  # altura onde o arco começa
    # contorno da abertura (de baixo-esq. subindo pelo arco até baixo-dir.)
    hole = [(-ow, 0.0), (-ow, spring)]
    for k in range(1, seg):
        t = math.pi - math.pi * k / seg
        hole.append((math.cos(t) * ow, spring + math.sin(t) * ow))
    hole += [(ow, spring), (ow, 0.0)]
    # a parede fica no plano XZ local (Y = espessura)
    def v(x, z, y):
        return bm.verts.new(mtx @ Vector((x, y, z)))
    for side, y in ((0, -thick * 0.5), (1, thick * 0.5)):
        # faixas: liga contorno externo (esq., topo, dir.) à abertura
        outer_l = v(-hw, 0, y)
        outer_tl = v(-hw, height, y)
        outer_tr = v(hw, height, y)
        outer_r = v(hw, 0, y)
        hv = [v(x, z, y) for (x, z) in hole]
        n = len(hv)
        mid = n // 2
        faces = []
        # lado esquerdo: outer_l, outer_tl, e metade esquerda do arco
        faces.append([outer_l, outer_tl] + list(reversed(hv[:mid + 1])))
        faces.append([outer_tl, outer_tr] + list(reversed(hv[mid:mid + 1])) )
        faces.append([outer_tr, outer_r] + list(reversed(hv[mid:])))
        for f in faces:
            if len(set(f)) >= 3:
                face = bm.faces.new(f if side == 0 else list(reversed(f)))
    # intradorso (espessura da abertura)
    for k in range(len(hole) - 1):
        (x0, z0), (x1, z1) = hole[k], hole[k + 1]
        add_quad(BM[m_frame or m], [mtx @ Vector((x0, -thick * 0.5, z0)), mtx @ Vector((x1, -thick * 0.5, z1)),
                                    mtx @ Vector((x1, thick * 0.5, z1)), mtx @ Vector((x0, thick * 0.5, z0))])
    # laterais e topo da parede
    add_quad(bm, [mtx @ Vector((-hw, -thick * 0.5, 0)), mtx @ Vector((-hw, thick * 0.5, 0)),
                  mtx @ Vector((-hw, thick * 0.5, height)), mtx @ Vector((-hw, -thick * 0.5, height))])
    add_quad(bm, [mtx @ Vector((hw, -thick * 0.5, 0)), mtx @ Vector((hw, -thick * 0.5, height)),
                  mtx @ Vector((hw, thick * 0.5, height)), mtx @ Vector((hw, thick * 0.5, 0))])
    add_quad(bm, [mtx @ Vector((-hw, -thick * 0.5, height)), mtx @ Vector((-hw, thick * 0.5, height)),
                  mtx @ Vector((hw, thick * 0.5, height)), mtx @ Vector((hw, -thick * 0.5, height))])


def near_gate(a_deg, half_span):
    for g in GATES:
        d = (a_deg - g + 180.0) % 360.0 - 180.0
        if abs(d) < half_span:
            return True
    return False


# ------------------------------------------------------------------ arena
def arena_floor():
    # areia: disco com leve ondulação nas bordas
    bm = BM["areia"]
    n = SEG
    c = bm.verts.new((0, 0, 0))
    ring = [bm.verts.new((math.sin(2 * math.pi * i / n) * (R + 0.6), math.cos(2 * math.pi * i / n) * (R + 0.6), 0)) for i in range(n)]
    for i in range(n):
        bm.faces.new((c, ring[(i + 1) % n], ring[i]))
    # chão de fora (terra e grama)
    ring_prism("terra", OUTER_R + 2.6, OUTER_R + 9.0, -0.05, 0.0, inner=False, outer=False)
    ring_prism("grama", OUTER_R + 9.0, 140.0, -0.1, -0.05, seg=48, inner=False, outer=False)


GATE_HALF_DEG = math.degrees((GATE_W * 0.5 + 0.5) / R)


def podium_wall():
    skip = lambda a: near_gate(a, GATE_HALF_DEG)
    # muro principal
    ring_prism("pedra", R, R + WALL_T, 0.0, WALL_H, skip=skip)
    # rodapé escuro
    ring_prism("pedra_escura", R - 0.12, R, 0.0, 0.55, skip=skip, top=True, outer=False)
    # cornija (coroamento) saliente
    ring_prism("pedra_clara", R - 0.25, R + WALL_T + 0.1, WALL_H, WALL_H + 0.28, skip=skip, bottom=True)
    # pilastras
    for i in range(48):
        a = i * 7.5 + 3.75
        if near_gate(a, GATE_HALF_DEG + 2.0):
            continue
        box("pedra_clara", (0.42, 0.16, WALL_H - 0.55), Vector((0, R - 0.07, 0.55 + (WALL_H - 0.55) * 0.5)), rot_z=-a)
    # portões: arco com túnel escuro atrás
    for g in GATES:
        span = GATE_W + 1.6
        arch_wall("pedra_clara", span, WALL_H + 0.28, WALL_T + 0.3, GATE_W, GATE_H,
                  Vector((0, R + WALL_T * 0.5 - 0.15, 0)), -g, m_frame="pedra_escura", seg=10)
        # túnel
        box("escuro", (GATE_W, 0.2, GATE_H), Vector((0, R + WALL_T + 3.0, GATE_H * 0.5)), rot_z=-g)
        box("pedra_escura", (0.4, 3.0, GATE_H), Vector((-GATE_W * 0.5 - 0.2, R + WALL_T + 1.5, GATE_H * 0.5)), rot_z=-g)
        box("pedra_escura", (0.4, 3.0, GATE_H), Vector((GATE_W * 0.5 + 0.2, R + WALL_T + 1.5, GATE_H * 0.5)), rot_z=-g)
        box("pedra_escura", (GATE_W + 0.8, 3.0, 0.4), Vector((0, R + WALL_T + 1.5, GATE_H + 0.2)), rot_z=-g)
        # pedra-chave
        box("pedra_clara", (0.5, 0.3, 0.6), Vector((0, R - 0.1, GATE_H + 0.05)), rot_z=-g)


def cavea():
    """Arquibancada: degraus em anel, escadarias radiais e um corredor no meio."""
    skip_gate = lambda a: near_gate(a, GATE_HALF_DEG + 0.5) and False
    # base maciça sob as arquibancadas (preenche até o muro)
    ring_prism("pedra", R + WALL_T, CAVEA_R0, 0.0, CAVEA_Z0, inner=False, outer=False)
    for k in range(ROWS):
        r0 = CAVEA_R0 + k * ROW_DEPTH
        z1 = CAVEA_Z0 + (k + 1) * ROW_RISE
        m = "degrau" if k % 2 == 0 else "pedra"
        # degrau (tampo + espelho)
        ring_prism(m, r0, r0 + ROW_DEPTH, CAVEA_Z0 + k * ROW_RISE, z1, inner=True, outer=False)
        # borda clara do assento
        ring_prism("pedra_clara", r0, r0 + 0.12, z1, z1 + 0.04, inner=True, outer=False)
    # mureta na frente da primeira fileira
    ring_prism("pedra_clara", CAVEA_R0 - 0.2, CAVEA_R0, CAVEA_Z0 - 0.3, CAVEA_Z0 + 0.6, skip=lambda a: abs(((a - 180) + 180) % 360 - 180) < 8)
    # escadarias radiais (degraus pela metade da altura)
    for s in range(16):
        a = s * 22.5 + 11.25
        for k in range(ROWS * 2):
            r = CAVEA_R0 + k * ROW_DEPTH * 0.5 + ROW_DEPTH * 0.25
            z = CAVEA_Z0 + (k + 1) * ROW_RISE * 0.5
            box("pedra_escura", (1.3, ROW_DEPTH * 0.5, 0.06), Vector((0, r, z + 0.02)), rot_z=-a)
            box("pedra_clara", (1.3, 0.08, ROW_RISE * 0.5), Vector((0, r - ROW_DEPTH * 0.25, z - ROW_RISE * 0.25)), rot_z=-a)
        # muretas laterais da escada
        for side in (-1, 1):
            for k in range(ROWS):
                r = CAVEA_R0 + (k + 0.5) * ROW_DEPTH
                z = CAVEA_Z0 + (k + 1) * ROW_RISE
                box("pedra_clara", (0.12, ROW_DEPTH, 0.3), Vector((side * 0.72, r, z + 0.15)), rot_z=-a)
    # vomitórios (entradas do público) na metade da arquibancada
    for s in range(8):
        a = s * 45.0 + 22.5
        k = 4
        r = CAVEA_R0 + k * ROW_DEPTH
        z = CAVEA_Z0 + k * ROW_RISE
        arch_wall("pedra_clara", 2.4, 2.4, 0.3, 1.3, 2.0, Vector((0, r + 0.05, z)), -a, m_frame="pedra_escura", seg=6)
        box("escuro", (1.3, 0.1, 2.0), Vector((0, r + 0.5, z + 1.0)), rot_z=-a)


def facade():
    """Muro externo: lado de dentro (atrás da última fileira) e fachada com três
    andares de arcos, à moda do Coliseu romano."""
    top_z = CAVEA_Z1
    # parede alta atrás da última fileira, com arcos cegos
    bays = 48
    for i in range(bays):
        a = 360.0 * i / bays
        w = 2 * math.pi * (OUTER_R + 0.3) / bays * 1.01
        arch_wall("pedra", w, 4.2, 0.6, w * 0.5, 3.0, Vector((0, OUTER_R + 0.3, top_z)), -a, m_frame="pedra_escura", seg=6)
        box("escuro", (w * 0.5, 0.05, 3.0), Vector((0, OUTER_R + 0.62, top_z + 1.5)), rot_z=-a)
    ring_prism("pedra_clara", OUTER_R - 0.05, OUTER_R + 0.7, top_z + 4.2, top_z + 4.6, bottom=True)
    # parapeito com ameias
    for i in range(bays * 2):
        a = 360.0 * i / (bays * 2)
        if i % 2 == 0:
            box("pedra", (1.4, 0.6, 0.8), Vector((0, OUTER_R + 0.3, top_z + 5.0)), rot_z=-a)
    # fachada externa: 3 andares de arcos
    fr = OUTER_R + 0.6
    floor_h = [0.0, 6.0, 11.5]
    heights = [6.0, 5.5, 5.5]
    for f, (z0, h) in enumerate(zip(floor_h, heights)):
        for i in range(bays):
            a = 360.0 * i / bays
            w = 2 * math.pi * (fr + 0.5) / bays * 1.01
            arch_wall("pedra" if f != 1 else "pedra_clara", w, h, 1.0, w * 0.56, h * 0.72,
                      Vector((0, fr + 0.5, z0)), -a, m_frame="pedra_escura", seg=6)
            # meia-coluna entre os arcos
            cyl("pedra_clara", 0.28, h - 0.5, Vector((0, fr - 0.05, z0)), seg=6, rot_z=-(a + 360.0 / bays * 0.5))
        ring_prism("pedra_clara", fr - 0.25, fr + 1.05, z0 + h - 0.35, z0 + h, bottom=True)
    # o "telhado" entre a fachada e a parede de dentro
    ring_prism("pedra_escura", OUTER_R + 0.6, fr + 1.0, top_z + 4.5, top_z + 4.6, inner=False, outer=False)
    # mastros do toldo (velário)
    for i in range(24):
        a = 360.0 * i / 24 + 7.5
        cyl("madeira", 0.09, 7.0, Vector((0, OUTER_R + 0.3, top_z + 4.6)), seg=5, rot_z=-a)


def velarium():
    """Toldos de lona esticados por cima de parte da arquibancada (dão sombra)."""
    top_z = CAVEA_Z1 + 10.5
    n = 24
    for i in range(n):
        a0 = 360.0 * i / n + 7.5
        a1 = a0 + 360.0 / n
        # só a metade norte tem toldo (o sol vem do sul-oeste)
        mid = (a0 + a1) * 0.5
        if not (100 < mid < 290):
            continue
        m = "vermelho" if i % 2 == 0 else "creme"
        bm = BM[m]
        r_out = OUTER_R + 0.3
        r_in = R + 6.5
        def p(r, a, z):
            a = math.radians(a)
            return Vector((math.sin(a) * r, math.cos(a) * r, z))
        sag = 0.8
        pts = [p(r_out, a0, top_z), p(r_out, a1, top_z), p(r_in, a1, top_z - 4.0), p(r_in, a0, top_z - 4.0)]
        midp = [p((r_out + r_in) * 0.5, a0, top_z - 2.0 - sag), p((r_out + r_in) * 0.5, a1, top_z - 2.0 - sag)]
        # duas faixas (com uma barriga no meio) e dupla face
        for quad in ([pts[0], pts[1], midp[1], midp[0]], [midp[0], midp[1], pts[2], pts[3]]):
            add_quad(bm, quad)
            add_quad(bm, list(reversed(quad)))
        # cordas até o mastro
        box("madeira", (0.03, 0.03, 0.03), p(r_in, a0, top_z - 4.0))


def emperor_box():
    """Camarote do imperador em cima do portão sul (180°)."""
    a = 180.0
    rz = -a
    base_r = R + 0.2
    z = WALL_H + 0.28
    # plataforma saliente
    box("pedra_clara", (9.0, 3.6, 0.4), Vector((0, base_r + 1.2, z + 0.2)), rot_z=rz)
    box("pedra", (9.0, 0.4, 1.1), Vector((0, base_r - 0.4, z + 0.95)), rot_z=rz)
    for k in range(9):
        cyl("pedra_clara", 0.09, 0.8, Vector((-3.8 + k * 0.95, base_r - 0.4, z + 0.4)), seg=6, rot_z=rz)
    box("pedra_clara", (9.2, 0.5, 0.15), Vector((0, base_r - 0.4, z + 1.45)), rot_z=rz)
    # colunas e telhado com frontão
    for sx in (-4.0, -1.4, 1.4, 4.0):
        cyl("pedra_clara", 0.3, 4.4, Vector((sx, base_r - 0.1, z + 0.4)), seg=8, rot_z=rz)
        box("pedra_clara", (0.8, 0.8, 0.3), Vector((sx, base_r - 0.1, z + 4.95)), rot_z=rz)
    box("pedra_clara", (9.6, 4.4, 0.6), Vector((0, base_r + 1.3, z + 5.4)), rot_z=rz)
    # frontão triangular
    bm = BM["pedra"]
    mtx = Matrix.Rotation(math.radians(rz), 4, "Z")
    yb = base_r - 0.85
    tri_f = [Vector((-4.8, yb, z + 5.7)), Vector((4.8, yb, z + 5.7)), Vector((0, yb, z + 7.4))]
    tri_b = [Vector((-4.8, yb + 4.4, z + 5.7)), Vector((4.8, yb + 4.4, z + 5.7)), Vector((0, yb + 4.4, z + 7.4))]
    vf = [bm.verts.new(mtx @ p) for p in tri_f]
    vb = [bm.verts.new(mtx @ p) for p in tri_b]
    bm.faces.new(vf)
    bm.faces.new(list(reversed(vb)))
    bmt = BM["telha"]
    for (a1, b1) in ((0, 2), (2, 1)):
        p0, p1 = tri_f[a1], tri_f[b1]
        q0, q1 = tri_b[a1], tri_b[b1]
        add_quad(bmt, [mtx @ (p0 + Vector((0, -0.2, 0.06))), mtx @ (q0 + Vector((0, 0.2, 0.06))),
                       mtx @ (q1 + Vector((0, 0.2, 0.06))), mtx @ (p1 + Vector((0, -0.2, 0.06)))])
    box("ouro", (1.2, 0.1, 0.5), Vector((0, yb - 0.06, z + 6.3)), rot_z=rz)
    # cortinas e tapeçaria
    for sx in (-2.7, 2.7):
        box("vermelho", (1.6, 0.06, 3.6), Vector((sx, base_r + 0.25, z + 3.0)), rot_z=rz)
    box("vermelho", (3.0, 0.06, 2.6), Vector((0, base_r - 0.62, z - 1.4)), rot_z=rz)
    box("ouro", (3.0, 0.08, 0.12), Vector((0, base_r - 0.64, z - 0.15)), rot_z=rz)
    box("ouro", (3.0, 0.08, 0.12), Vector((0, base_r - 0.64, z - 2.65)), rot_z=rz)
    # tronos
    box("vermelho", (1.2, 1.0, 0.5), Vector((0, base_r + 1.8, z + 0.65)), rot_z=rz)
    box("ouro", (1.3, 0.2, 2.2), Vector((0, base_r + 2.3, z + 1.5)), rot_z=rz)
    # escada de acesso por trás
    box("pedra", (9.0, 4.0, 0.4), Vector((0, base_r + 3.2, z + 0.0)), rot_z=rz)


def hills():
    """Colinas e montanhas ao longe, para o horizonte não ficar vazio."""
    bm = BM["grama"]
    bmt = BM["terra"]
    for i in range(26):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(80, 125)
        h = random.uniform(8, 26)
        w = random.uniform(18, 40)
        c = Vector((math.sin(a) * d, math.cos(a) * d, -0.2))
        seg = 7
        base = [bm.verts.new(c + Vector((math.cos(2 * math.pi * k / seg + a) * w * random.uniform(0.7, 1.1),
                                          math.sin(2 * math.pi * k / seg + a) * w * random.uniform(0.7, 1.1), 0))) for k in range(seg)]
        mid = [bm.verts.new(c + (base[k].co - c) * 0.55 + Vector((0, 0, h * random.uniform(0.5, 0.7)))) for k in range(seg)]
        top = bm.verts.new(c + Vector((random.uniform(-3, 3), random.uniform(-3, 3), h)))
        for k in range(seg):
            j = (k + 1) % seg
            bm.faces.new((base[k], base[j], mid[j], mid[k]))
            bm.faces.new((mid[k], mid[j], top))
    # ciprestes espalhados (árvores típicas da paisagem)
    for i in range(60):
        a = random.uniform(0, 2 * math.pi)
        d = random.uniform(OUTER_R + 12, 75)
        c = Vector((math.sin(a) * d, math.cos(a) * d, 0))
        h = random.uniform(4, 8)
        cyl("madeira", 0.18, 1.0, c, seg=5)
        cyl("grama", 0.9, h, c + Vector((0, 0, 0.8)), seg=6, r_top=0.0)


# ------------------------------------------------------------------ monta e exporta
arena_floor()
podium_wall()
cavea()
facade()
velarium()
emperor_box()
hills()

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)

for name, bm in BM.items():
    if len(bm.faces) == 0:
        continue
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # leve variação de tom por face (visual "low-poly" facetado)
    col = bm.loops.layers.color.new("Col")
    for f in bm.faces:
        k = random.uniform(0.9, 1.05)
        for l in f.loops:
            l[col] = (k, k, k, 1.0)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("coliseu_" + name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(M[name])
    for p in me.polygons:
        p.use_smooth = False
    print("MALHA", name, len(me.polygons))

bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False)
print("EXPORTADO", OUT)
