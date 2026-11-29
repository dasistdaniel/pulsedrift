# Pulse Drift – prozedurale Low-Poly-Modelle.
# Wird über tools/blender_bridge.py an das Blender-MCP-Addon geschickt.
# Konvention: Nase zeigt nach Blender +Y (= Godot -Z / forward), oben ist +Z (= Godot +Y).
import bpy
import bmesh
import math
from mathutils import Matrix, Vector

EXPORT_DIR = "/home/daniel/Pulse Drift/assets/models/"
COLL_NAME = "PulseDrift_Models"


def get_mat(name, base, emit=(0, 0, 0), strength=0.0, rough=0.6, metal=0.1):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    try:
        mat.use_nodes = True
    except Exception:
        pass
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*base, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Emission Color"].default_value = (*emit, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def new_faces(bm, before):
    return [f for f in bm.faces if f not in before]


def set_mat(faces, idx):
    for f in faces:
        f.material_index = idx


def prism(bm, outline, z0, z1, mat, inset=0.0, raise_top=0.0):
    before = set(bm.faces)
    bot = [bm.verts.new((x, y, z0)) for x, y in outline]
    top = [bm.verts.new((x, y, z1)) for x, y in outline]
    n = len(outline)
    top_face = bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    if inset > 0:
        res = bmesh.ops.inset_individual(bm, faces=[top_face], thickness=inset, depth=raise_top)
    set_mat(new_faces(bm, before), mat)


def box(bm, cx, cy, sx, sy, z0, z1, mat, inset=0.0, raise_top=0.0):
    hx, hy = sx / 2, sy / 2
    prism(bm, [(cx - hx, cy - hy), (cx + hx, cy - hy), (cx + hx, cy + hy), (cx - hx, cy + hy)], z0, z1, mat, inset, raise_top)


def regular(n, r, rot=0.0):
    return [(r * math.cos(rot + i * 2 * math.pi / n), r * math.sin(rot + i * 2 * math.pi / n)) for i in range(n)]


def cone(bm, mat, segs, r1, r2, depth, matrix):
    before = set(bm.faces)
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth, matrix=matrix)
    set_mat(new_faces(bm, before), mat)


def rot_pts(pts, a, cx=0.0, cy=0.0):
    c, s_ = math.cos(a), math.sin(a)
    return [(cx + x * c - y * s_, cy + x * s_ + y * c) for x, y in pts]


def strip(bm, a, b, w, z0, z1, mat):
    """Schmaler Quader von Punkt a nach b (Draufsicht) – für Leuchtstreifen und Streben."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    l = math.hypot(dx, dy)
    nx, ny = -dy / l * w / 2, dx / l * w / 2
    prism(bm, [(a[0] - nx, a[1] - ny), (b[0] - nx, b[1] - ny), (b[0] + nx, b[1] + ny), (a[0] + nx, a[1] + ny)], z0, z1, mat)


def pyramid(bm, mat, segs, r, z0, h, cx=0.0, cy=0.0, rot=0.0):
    before = set(bm.faces)
    base = [bm.verts.new((cx + x, cy + y, z0)) for x, y in regular(segs, r, rot)]
    tip = bm.verts.new((cx, cy, z0 + h))
    bm.faces.new(list(reversed(base)))
    for i in range(segs):
        bm.faces.new((base[i], base[(i + 1) % segs], tip))
    set_mat(new_faces(bm, before), mat)


def ring_segments(bm, n, r0, r1, z0, z1, mat, gap=0.12, rot=0.0):
    """Ring aus n Segmenten (mit Lücken) – Rahmen um Kerne."""
    step = 2 * math.pi / n
    for i in range(n):
        a0, a1 = rot + i * step + gap / 2, rot + (i + 1) * step - gap / 2
        pts = [(r1 * math.cos(a0), r1 * math.sin(a0)), (r1 * math.cos(a1), r1 * math.sin(a1)),
               (r0 * math.cos(a1), r0 * math.sin(a1)), (r0 * math.cos(a0), r0 * math.sin(a0))]
        prism(bm, list(reversed(pts)), z0, z1, mat)


def mirror_x(pts):
    """Halbe Kontur (x >= 0, von vorne nach hinten) zu geschlossener Kontur spiegeln."""
    return pts + [(-x, y) for x, y in reversed(pts) if x != 0]


def build(name, mats, fn):
    coll = bpy.data.collections.get(COLL_NAME)
    if coll is None:
        coll = bpy.data.collections.new(COLL_NAME)
        bpy.context.scene.collection.children.link(coll)
    old = bpy.data.objects.get(name)
    if old:
        bpy.data.objects.remove(old, do_unlink=True)
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    fn(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = False  # Flat-Shading
    ob = bpy.data.objects.new(name, me)
    coll.objects.link(ob)
    return ob


def export(ob, display_x):
    vl = bpy.context.view_layer
    for o in vl.objects:
        o.select_set(False)
    ob.location = (0, 0, 0)
    ob.select_set(True)
    vl.objects.active = ob
    bpy.ops.export_scene.gltf(
        filepath=EXPORT_DIR + ob.name + ".glb",
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
    )
    ob.select_set(False)
    ob.location = (display_x, 0, 0)  # zum Anschauen in Blender nebeneinander stellen


# ---------- Materialien ----------
M_HULL = get_mat("PD_Hull", (0.82, 0.86, 0.92), rough=0.45, metal=0.2)
M_HULL_DARK = get_mat("PD_HullDark", (0.18, 0.22, 0.3), rough=0.5, metal=0.3)
M_CYAN = get_mat("PD_CyanGlow", (0.1, 0.8, 1.0), (0.1, 0.85, 1.0), 4.0)
M_CYAN_HOT = get_mat("PD_EngineGlow", (0.4, 0.95, 1.0), (0.35, 0.95, 1.0), 8.0)
M_RED_BODY = get_mat("PD_SwarmerBody", (0.32, 0.04, 0.06), rough=0.55, metal=0.2)
M_RED_DARK = get_mat("PD_SwarmerFin", (0.16, 0.02, 0.04), rough=0.6)
M_RED_EYE = get_mat("PD_SwarmerEye", (1.0, 0.2, 0.1), (1.0, 0.18, 0.08), 6.0)
M_SPIN_BODY = get_mat("PD_SpinnerBody", (0.11, 0.1, 0.15), rough=0.5, metal=0.4)
M_SPIN_PLATE = get_mat("PD_SpinnerPlate", (0.2, 0.18, 0.26), rough=0.45, metal=0.4)
M_SPIN_CORE = get_mat("PD_SpinnerCore", (1.0, 0.15, 0.75), (1.0, 0.12, 0.7), 4.0)
M_CAP_SHELL = get_mat("PD_CapsuleShell", (0.9, 0.92, 0.95), (0.9, 0.92, 0.95), 0.6, rough=0.3)
M_CAP_OFF = get_mat("PD_CapsuleOffense", (1.0, 0.5, 0.1), (1.0, 0.45, 0.08), 2.6)
M_CAP_DEF = get_mat("PD_CapsuleDefense", (0.1, 0.8, 1.0), (0.1, 0.8, 1.0), 2.6)


# ---------- Spielerschiff ----------
def player(bm):
    hull = [(0, 0.75), (0.16, 0.25), (0.62, -0.38), (0.6, -0.52), (0.2, -0.4), (0.14, -0.55),
            (-0.14, -0.55), (-0.2, -0.4), (-0.6, -0.52), (-0.62, -0.38), (-0.16, 0.25)]
    prism(bm, list(reversed(hull)), -0.06, 0.06, 0, inset=0.07, raise_top=0.06)
    # dunkle Rumpfplatte unten
    prism(bm, list(reversed([(0, 0.45), (0.22, -0.1), (0.16, -0.5), (-0.16, -0.5), (-0.22, -0.1)])), -0.12, -0.05, 1)
    # Rückenkamm hinter dem Cockpit
    prism(bm, mirror_x([(0, -0.08), (0.07, -0.16), (0.06, -0.46), (0, -0.5)]), 0.1, 0.17, 1)
    # Cockpit
    prism(bm, list(reversed([(0, 0.4), (0.08, 0.08), (0, -0.12), (-0.08, 0.08)])), 0.1, 0.2, 2, inset=0.03, raise_top=0.04)
    for s in (1, -1):
        # Lufteinlässe neben dem Cockpit
        prism(bm, [(s * 0.13, 0.12), (s * 0.24, -0.08), (s * 0.24, -0.22), (s * 0.13, -0.12)][:: (1 if s < 0 else -1)], 0.1, 0.16, 1)
        # Leuchtstreifen entlang der Flügel-Vorderkante
        strip(bm, (s * 0.24, 0.0), (s * 0.54, -0.36), 0.035, 0.12, 0.14, 2)
        # Flügelkanonen
        box(bm, s * 0.42, -0.12, 0.06, 0.36, 0.1, 0.17, 1)
        box(bm, s * 0.42, 0.08, 0.07, 0.06, 0.1, 0.18, 2)
        # Flügelspitzen-Akzente
        prism(bm, [(s * 0.6, -0.36), (s * 0.62, -0.38), (s * 0.6, -0.52), (s * 0.5, -0.5)][:: (1 if s < 0 else -1)], -0.05, 0.08, 2)
        # Triebwerke: Gehäuse + heiße Düse
        box(bm, s * 0.1, -0.53, 0.14, 0.12, -0.07, 0.11, 1)
        box(bm, s * 0.1, -0.6, 0.09, 0.06, -0.04, 0.08, 3)


ship = build("player_ship", [M_HULL, M_HULL_DARK, M_CYAN, M_CYAN_HOT], player)


# ---------- Swarmer ----------
def swarmer(bm):
    prism(bm, list(reversed([(0, 0.38), (0.22, 0), (0, -0.28), (-0.22, 0)])), -0.08, 0.06, 0, inset=0.05, raise_top=0.05)
    for s in (1, -1):
        fin = [(s * 0.18, 0.06), (s * 0.46, -0.22), (s * 0.16, -0.12)]
        prism(bm, fin if s < 0 else list(reversed(fin)), -0.04, 0.02, 1)
        # Kieferzangen vorne
        prism(bm, [(s * 0.06, 0.3), (s * 0.13, 0.36), (s * 0.08, 0.5), (s * 0.04, 0.38)][:: (1 if s < 0 else -1)], -0.03, 0.05, 1)
        # Flügelspitzen-Lichter
        box(bm, s * 0.42, -0.2, 0.06, 0.06, 0.0, 0.05, 2)
    prism(bm, list(reversed([(0, 0.3), (0.07, 0.17), (0, 0.1), (-0.07, 0.17)])), 0.06, 0.14, 2)
    # Rückgrat + Triebwerk
    box(bm, 0, -0.08, 0.05, 0.22, 0.08, 0.13, 1)
    box(bm, 0, -0.3, 0.12, 0.06, -0.05, 0.05, 2)


swarm = build("swarmer", [M_RED_BODY, M_RED_DARK, M_RED_EYE], swarmer)


# ---------- Spinner ----------
def spinner(bm):
    prism(bm, regular(8, 0.9, math.pi / 8), -0.15, 0.12, 0, inset=0.16, raise_top=0.07)
    prism(bm, regular(8, 0.55, math.pi / 8), 0.19, 0.24, 1)
    prism(bm, regular(8, 0.36, math.pi / 8), 0.24, 0.32, 2, inset=0.08, raise_top=0.04)
    for k in range(4):
        a = k * math.pi / 2
        barrel = [(0.7, -0.09), (1.22, -0.09), (1.22, 0.09), (0.7, 0.09)]
        prism(bm, rot_pts(barrel, a), -0.06, 0.1, 1)
        # Kühlrippen am Lauf
        for rr in (0.86, 1.02):
            prism(bm, rot_pts([(rr, -0.13), (rr + 0.06, -0.13), (rr + 0.06, 0.13), (rr, 0.13)], a), -0.04, 0.12, 1)
        tip = [(1.2, -0.11), (1.32, -0.11), (1.32, 0.11), (1.2, 0.11)]
        prism(bm, rot_pts(tip, a), -0.07, 0.11, 2)
        # Panzerplatten zwischen den Läufen
        b = a + math.pi / 4
        prism(bm, rot_pts([(0.6, -0.16), (0.78, -0.12), (0.78, 0.12), (0.6, 0.16)], b), 0.19, 0.25, 1)
        box_pts = rot_pts([(0.66, -0.03), (0.72, -0.03), (0.72, 0.03), (0.66, 0.03)], b)
        prism(bm, box_pts, 0.25, 0.28, 2)
    # Kernring
    ring_segments(bm, 8, 0.4, 0.47, 0.24, 0.3, 0, gap=0.25)


spin = build("spinner", [M_SPIN_BODY, M_SPIN_PLATE, M_SPIN_CORE], spinner)


# ---------- Powerup-Kapseln ----------
def capsule(bm):
    to_y = Matrix.Rotation(-math.pi / 2, 4, "X")
    cone(bm, 0, 8, 0.2, 0.2, 0.36, to_y)
    cone(bm, 0, 8, 0.2, 0.0, 0.16, Matrix.Translation((0, 0.26, 0)) @ to_y)
    cone(bm, 0, 8, 0.0, 0.2, 0.16, Matrix.Translation((0, -0.26, 0)) @ to_y)
    cone(bm, 1, 8, 0.225, 0.225, 0.14, to_y)


cap_off = build("capsule_offense", [M_CAP_SHELL, M_CAP_OFF], capsule)
cap_def = build("capsule_defense", [M_CAP_SHELL, M_CAP_DEF], capsule)

# ---------- Heavy / Mini-Boss ----------
# Achtung: Nase zeigt hier nach Blender -Y (= Godot +Z), der Boss blickt also nach unten zum Spieler.
M_HEAVY_BODY = get_mat("PD_HeavyBody", (0.12, 0.11, 0.15), rough=0.5, metal=0.45)
M_HEAVY_PLATE = get_mat("PD_HeavyPlate", (0.3, 0.28, 0.36), rough=0.45, metal=0.4)
M_HEAVY_GLOW = get_mat("PD_HeavyGlow", (1.0, 0.35, 0.08), (1.0, 0.32, 0.06), 3.0)
M_HEAVY_CORE = get_mat("PD_HeavyCore", (1.0, 0.55, 0.15), (1.0, 0.5, 0.12), 3.2)


def heavy_hull(bm):
    half = [(0, -1.95), (0.9, -1.55), (2.0, -0.9), (3.3, -0.55), (3.45, 0.45), (2.6, 1.05),
            (1.5, 0.85), (0.9, 1.6), (0, 1.75)]
    prism(bm, mirror_x(half), -0.25, 0.12, 0, inset=0.22, raise_top=0.1)
    # Rückgrat
    spine = [(0, -1.5), (0.55, -1.0), (0.6, 1.3), (0, 1.55), (-0.6, 1.3), (-0.55, -1.0)]
    prism(bm, spine, 0.2, 0.34, 1, inset=0.1, raise_top=0.06)
    # Kern-Fassung + Kern
    prism(bm, regular(8, 0.95, math.pi / 8), 0.3, 0.42, 1)
    prism(bm, regular(8, 0.62, math.pi / 8), 0.42, 0.56, 3, inset=0.14, raise_top=0.08)
    # Geschütz-Sockel (Positionen müssen zu heavy.gd MOUNTS passen)
    for mx, my in ((1.5, -0.5), (-1.5, -0.5), (2.7, 0.3), (-2.7, 0.3)):
        prism(bm, [(mx + x, my + y) for x, y in regular(6, 0.55)], 0.15, 0.26, 1)
    for sx in (1, -1):
        # Triebwerke hinten + Bug-Lichter
        box(bm, sx * 1.2, 1.72, 0.55, 0.2, -0.1, 0.18, 2)
        box(bm, sx * 2.95, 0.72, 0.4, 0.16, -0.1, 0.14, 2)
        prism(bm, [(sx * 0.55, -1.55), (sx * 0.95, -1.3), (sx * 0.8, -1.2)][:: sx], 0.12, 0.2, 2)
        # Panzerplatten auf den Flügeln
        prism(bm, [(sx * 2.05, -0.55), (sx * 3.15, -0.3), (sx * 3.2, -0.05), (sx * 2.15, -0.15)][:: sx], 0.2, 0.27, 1)
        prism(bm, [(sx * 1.95, 0.25), (sx * 2.2, 0.85), (sx * 1.6, 0.75), (sx * 1.0, 0.2)][:: sx], 0.2, 0.26, 1)
        # Fensterreihe am Rumpf
        for k in range(4):
            box(bm, sx * 0.78, -0.75 + k * 0.32, 0.08, 0.14, 0.2, 0.25, 2)
        # Leuchtnaht zur Flügelspitze
        strip(bm, (sx * 0.95, -0.95), (sx * 3.1, -0.45), 0.05, 0.2, 0.23, 2)
        # Kühlrippen hinten
        for k in range(3):
            box(bm, sx * (0.25 + k * 0.14), 1.25, 0.07, 0.35, 0.34, 0.42, 0)
    # Kommandoturm
    prism(bm, mirror_x([(0, 0.95), (0.32, 1.05), (0.28, 1.4), (0, 1.48)]), 0.34, 0.52, 0, inset=0.06, raise_top=0.04)
    box(bm, 0, 1.0, 0.36, 0.05, 0.44, 0.5, 2)
    # Antennen
    box(bm, 0.4, 1.2, 0.04, 0.5, 0.34, 0.6, 1)
    box(bm, -0.4, 1.3, 0.04, 0.35, 0.34, 0.55, 1)


hull = build("heavy_hull", [M_HEAVY_BODY, M_HEAVY_PLATE, M_HEAVY_GLOW, M_HEAVY_CORE], heavy_hull)


def heavy_turret(bm):
    # Nase/Rohre zeigen nach +Y (= Godot -Z), wird im Spiel per rotation.y auf den Spieler gedreht
    prism(bm, regular(8, 0.45, math.pi / 8), -0.05, 0.12, 0, inset=0.1, raise_top=0.08)
    prism(bm, [(-0.22, -0.3), (0.22, -0.3), (0.26, 0.15), (0, 0.3), (-0.26, 0.15)], 0.2, 0.32, 1)
    for sx in (1, -1):
        box(bm, sx * 0.1, 0.5, 0.09, 0.55, 0.2, 0.29, 1)
        box(bm, sx * 0.1, 0.8, 0.12, 0.08, 0.19, 0.3, 2)
        # Seitenpanzer + Munitionskasten
        prism(bm, [(sx * 0.26, 0.12), (sx * 0.36, 0.0), (sx * 0.34, -0.26), (sx * 0.22, -0.3)][:: (1 if sx < 0 else -1)], 0.18, 0.3, 0)
        box(bm, sx * 0.12, -0.36, 0.1, 0.1, 0.3, 0.36, 2)
    box(bm, 0, -0.05, 0.16, 0.08, 0.32, 0.37, 2)


turret = build("heavy_turret", [M_HEAVY_BODY, M_HEAVY_PLATE, M_HEAVY_GLOW], heavy_turret)

# ---------- Dasher (gelb): schmaler Pfeil, sticht in Linie ----------
M_DASH_BODY = get_mat("PD_DasherBody", (0.2, 0.17, 0.05), rough=0.5, metal=0.3)
M_DASH_GLOW = get_mat("PD_DasherGlow", (1.0, 0.85, 0.15), (1.0, 0.82, 0.12), 3.5)
M_DASH_PLATE = get_mat("PD_DasherPlate", (0.36, 0.31, 0.12), rough=0.45, metal=0.35)


def dasher(bm):
    prism(bm, mirror_x([(0, 0.8), (0.13, 0.25), (0.34, -0.42), (0.14, -0.3), (0, -0.45)]), -0.07, 0.06, 0, inset=0.04, raise_top=0.05)
    prism(bm, mirror_x([(0, 0.62), (0.05, 0.3), (0, 0.2)]), 0.1, 0.15, 1)
    # Rückenplatte
    prism(bm, mirror_x([(0, 0.18), (0.08, 0.05), (0.07, -0.3), (0, -0.36)]), 0.08, 0.14, 2)
    for sx in (1, -1):
        box(bm, sx * 0.22, -0.4, 0.1, 0.1, -0.05, 0.07, 1)
        # Seitenklingen
        prism(bm, [(sx * 0.2, -0.05), (sx * 0.42, -0.2), (sx * 0.3, -0.12)][:: sx], -0.03, 0.04, 2)
        strip(bm, (sx * 0.1, 0.35), (sx * 0.27, -0.3), 0.03, 0.1, 0.12, 1)
    box(bm, 0, -0.46, 0.1, 0.06, -0.04, 0.06, 1)


dash_ob = build("dasher", [M_DASH_BODY, M_DASH_GLOW, M_DASH_PLATE], dasher)


# ---------- Sniper (grün): Sockel mit langem Lauf ----------
M_SNIPE_BODY = get_mat("PD_SniperBody", (0.06, 0.15, 0.13), rough=0.5, metal=0.35)
M_SNIPE_PLATE = get_mat("PD_SniperPlate", (0.14, 0.26, 0.23), rough=0.45, metal=0.35)
M_SNIPE_GLOW = get_mat("PD_SniperGlow", (0.3, 1.0, 0.45), (0.25, 1.0, 0.4), 3.5)


def sniper(bm):
    prism(bm, regular(6, 0.48, math.pi / 6), -0.1, 0.1, 0, inset=0.1, raise_top=0.06)
    box(bm, 0, 0.62, 0.1, 0.95, 0.12, 0.22, 1)
    box(bm, 0, 1.08, 0.16, 0.08, 0.1, 0.24, 2)
    # Mündungsbremse + Zielfernrohr
    box(bm, 0, 0.98, 0.2, 0.05, 0.11, 0.23, 1)
    box(bm, 0.09, 0.35, 0.07, 0.3, 0.2, 0.3, 1)
    box(bm, 0.09, 0.51, 0.06, 0.03, 0.22, 0.29, 2)
    prism(bm, regular(4, 0.14, math.pi / 4), 0.2, 0.32, 2)
    for sx in (1, -1):
        prism(bm, [(sx * 0.4, 0.15), (sx * 0.62, -0.25), (sx * 0.36, -0.2)][:: sx], -0.06, 0.03, 1)
        # Stützbeine hinten
        strip(bm, (sx * 0.2, -0.3), (sx * 0.42, -0.62), 0.07, -0.08, 0.02, 1)
        box(bm, sx * 0.42, -0.62, 0.1, 0.1, -0.08, 0.04, 2)
        # Kühlschlitze am Sockel
        for k in range(2):
            box(bm, sx * 0.22, -0.05 - k * 0.1, 0.12, 0.04, 0.16, 0.19, 1)


snipe_ob = build("sniper", [M_SNIPE_BODY, M_SNIPE_PLATE, M_SNIPE_GLOW], sniper)


# ---------- Splitter (violett): drei Kapseln um einen Kern ----------
M_SPLIT_BODY = get_mat("PD_SplitterBody", (0.16, 0.08, 0.22), rough=0.5, metal=0.3)
M_SPLIT_GLOW = get_mat("PD_SplitterGlow", (0.75, 0.3, 1.0), (0.7, 0.28, 1.0), 3.5)
M_SPLIT_PLATE = get_mat("PD_SplitterPlate", (0.3, 0.18, 0.38), rough=0.45, metal=0.3)


def splitter(bm):
    prism(bm, regular(3, 0.32, math.pi / 2), -0.08, 0.1, 1, inset=0.06, raise_top=0.05)
    for k in range(3):
        a = math.pi / 2 + k * 2 * math.pi / 3
        cx, cy = math.cos(a) * 0.45, math.sin(a) * 0.45
        prism(bm, [(cx + x, cy + y) for x, y in regular(6, 0.27, a)], -0.1, 0.08, 0, inset=0.06, raise_top=0.05)
        prism(bm, [(cx + x, cy + y) for x, y in regular(6, 0.08, a)], 0.12, 0.18, 1)
        # Klammern zwischen den Kapseln (Sollbruchstellen)
        b = a + math.pi / 3
        strip(bm, (math.cos(b) * 0.2, math.sin(b) * 0.2), (math.cos(b) * 0.52, math.sin(b) * 0.52), 0.08, 0.0, 0.12, 2)
        # Panzerkappe außen auf jeder Kapsel
        prism(bm, rot_pts([(0.6, -0.12), (0.68, -0.06), (0.68, 0.06), (0.6, 0.12)], a), 0.08, 0.15, 2)


split_ob = build("splitter", [M_SPLIT_BODY, M_SPLIT_GLOW, M_SPLIT_PLATE], splitter)


# ---------- Brutmutter (Träger-Boss, pink): zwei Hangars, die Swarmer ausspucken ----------
# Nase nach Blender -Y (= Godot +Z, zum Spieler).
M_CARR_BODY = get_mat("PD_CarrierBody", (0.13, 0.06, 0.11), rough=0.5, metal=0.4)
M_CARR_PLATE = get_mat("PD_CarrierPlate", (0.32, 0.2, 0.3), rough=0.45, metal=0.4)
M_CARR_GLOW = get_mat("PD_CarrierGlow", (1.0, 0.25, 0.6), (1.0, 0.22, 0.58), 3.0)
M_CARR_CORE = get_mat("PD_CarrierCore", (1.0, 0.45, 0.75), (1.0, 0.4, 0.72), 3.0)


def carrier_hull(bm):
    half = [(0, -2.2), (0.7, -2.05), (1.3, -1.35), (3.5, -1.05), (3.75, 0.2), (3.2, 1.0),
            (1.9, 1.15), (1.35, 2.0), (0.5, 2.25), (0, 2.25)]
    prism(bm, mirror_x(half), -0.25, 0.1, 0, inset=0.2, raise_top=0.1)
    # Hangar-Buchten (Positionen müssen zu carrier.gd BAYS passen)
    for sx in (1, -1):
        prism(bm, [(sx * 1.6, -0.8), (sx * 3.25, -0.8), (sx * 3.3, 0.6), (sx * 1.6, 0.6)][:: (1 if sx < 0 else -1)], 0.18, 0.22, 1)
        # Landebahn-Lichter vor den Hangars
        for k in range(4):
            box(bm, sx * (1.75 + k * 0.45), -0.95, 0.18, 0.07, 0.2, 0.24, 2)
        # Triebwerke
        box(bm, sx * 0.75, 2.2, 0.5, 0.18, -0.12, 0.16, 2)
        box(bm, sx * 2.4, 1.1, 0.7, 0.16, -0.12, 0.14, 2)
        # Bugzinken
        prism(bm, [(sx * 0.35, -2.1), (sx * 0.6, -2.6), (sx * 0.8, -2.0)][:: (1 if sx < 0 else -1)], -0.15, 0.12, 1)
        box(bm, sx * 0.6, -2.48, 0.1, 0.12, 0.08, 0.14, 2)
        # Seitliche Panzerrippen
        for k in range(3):
            box(bm, sx * 1.35, 0.9 + k * 0.32, 0.5, 0.12, 0.2, 0.3, 1)
    # Mittlerer Rumpfkamm mit Kern
    prism(bm, mirror_x([(0, -1.9), (0.7, -1.3), (0.8, 1.2), (0.4, 1.9), (0, 2.0)]), 0.2, 0.34, 1, inset=0.1, raise_top=0.06)
    prism(bm, regular(6, 0.85, math.pi / 6), 0.3, 0.42, 0)
    prism(bm, regular(6, 0.55, math.pi / 6), 0.42, 0.56, 3, inset=0.12, raise_top=0.08)
    ring_segments(bm, 6, 0.86, 1.02, 0.3, 0.46, 1, gap=0.3, rot=math.pi / 6)
    # Leuchtstreifen auf dem Kamm
    for k in range(3):
        box(bm, 0, -1.65 + k * 0.28, 0.5 - k * 0.1, 0.07, 0.38, 0.42, 2)
    box(bm, 0, 1.45, 0.3, 0.3, 0.38, 0.48, 2)


carr_ob = build("carrier_hull", [M_CARR_BODY, M_CARR_PLATE, M_CARR_GLOW, M_CARR_CORE], carrier_hull)


def carrier_bay(bm):
    # Hangar: Tor zeigt nach -Y (Godot +Z, zum Spieler)
    prism(bm, [(-0.7, -0.75), (0.7, -0.75), (0.78, 0.55), (0.5, 0.75), (-0.5, 0.75), (-0.78, 0.55)], -0.05, 0.3, 1, inset=0.12, raise_top=0.06)
    # Torbogen + leuchtende Öffnung
    box(bm, 0, -0.78, 1.1, 0.12, -0.02, 0.36, 0)
    box(bm, 0, -0.84, 0.8, 0.06, 0.0, 0.26, 2)
    # Dachrippen
    for k in range(3):
        box(bm, 0, -0.35 + k * 0.32, 1.2, 0.1, 0.36, 0.44, 0)
    for sx in (1, -1):
        box(bm, sx * 0.62, 0.45, 0.14, 0.14, 0.36, 0.48, 2)


bay_ob = build("carrier_bay", [M_CARR_BODY, M_CARR_PLATE, M_CARR_GLOW], carrier_bay)


# ---------- Prisma (Wächter-Boss, violett): Kristallkern mit Laser-Emittern ----------
M_WARD_BODY = get_mat("PD_WardenBody", (0.08, 0.08, 0.17), rough=0.45, metal=0.5)
M_WARD_PLATE = get_mat("PD_WardenPlate", (0.22, 0.22, 0.38), rough=0.4, metal=0.45)
M_WARD_CRYSTAL = get_mat("PD_WardenCrystal", (0.45, 0.35, 1.0), (0.42, 0.3, 1.0), 0.8, rough=0.2)
M_WARD_GLOW = get_mat("PD_WardenGlow", (0.8, 0.75, 1.0), (0.75, 0.7, 1.0), 3.2)


def warden_core(bm):
    # Sockel-Achteck mit Fase
    prism(bm, regular(8, 1.55, math.pi / 8), -0.25, 0.05, 0, inset=0.2, raise_top=0.08)
    # Kristall
    prism(bm, regular(6, 0.8, 0.0), 0.1, 0.3, 2)
    pyramid(bm, 2, 6, 0.8, 0.3, 0.75)
    # Rahmenring
    ring_segments(bm, 8, 1.05, 1.3, 0.12, 0.26, 1, gap=0.2, rot=math.pi / 8)
    # Vier Laser-Emitter
    for k in range(4):
        a = k * math.pi / 2
        prism(bm, rot_pts([(1.2, -0.22), (1.85, -0.14), (1.85, 0.14), (1.2, 0.22)], a), -0.1, 0.2, 1)
        prism(bm, rot_pts([(1.85, -0.1), (2.0, -0.1), (2.0, 0.1), (1.85, 0.1)], a), -0.08, 0.22, 3)
        # kleine Leuchtpunkte dazwischen
        b = a + math.pi / 4
        prism(bm, rot_pts([(1.38, -0.06), (1.5, -0.06), (1.5, 0.06), (1.38, 0.06)], b), 0.13, 0.2, 3)


ward_ob = build("warden_core", [M_WARD_BODY, M_WARD_PLATE, M_WARD_CRYSTAL, M_WARD_GLOW], warden_core)


def warden_node(bm):
    prism(bm, regular(3, 0.5, math.pi / 2), -0.1, 0.08, 0, inset=0.08, raise_top=0.05)
    prism(bm, regular(3, 0.26, math.pi / 2), 0.13, 0.2, 2)
    pyramid(bm, 2, 3, 0.26, 0.2, 0.35, rot=math.pi / 2)
    for k in range(3):
        a = math.pi / 2 + k * 2 * math.pi / 3
        prism(bm, rot_pts([(0.45, -0.08), (0.7, -0.03), (0.7, 0.03), (0.45, 0.08)], a), -0.05, 0.1, 1)
        prism(bm, rot_pts([(0.66, -0.05), (0.74, -0.05), (0.74, 0.05), (0.66, 0.05)], a), -0.04, 0.12, 3)


wnode_ob = build("warden_node", [M_WARD_BODY, M_WARD_PLATE, M_WARD_CRYSTAL, M_WARD_GLOW], warden_node)

all_models = [ship, swarm, spin, cap_off, cap_def, hull, turret, dash_ob, snipe_ob, split_ob,
              carr_ob, bay_ob, ward_ob, wnode_ob]
for i, ob in enumerate(all_models):
    export(ob, 3 + i * 4)
print("exported:", [o.name for o in all_models])
