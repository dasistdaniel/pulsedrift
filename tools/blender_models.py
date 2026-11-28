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
    # Cockpit
    prism(bm, list(reversed([(0, 0.4), (0.08, 0.08), (0, -0.12), (-0.08, 0.08)])), 0.1, 0.2, 2, inset=0.03, raise_top=0.04)
    # Flügelspitzen-Akzente
    for s in (1, -1):
        prism(bm, [(s * 0.6, -0.36), (s * 0.62, -0.38), (s * 0.6, -0.52), (s * 0.5, -0.5)][:: (1 if s < 0 else -1)], -0.05, 0.08, 2)
        box(bm, s * 0.1, -0.56, 0.1, 0.08, -0.05, 0.07, 3)  # Triebwerke


ship = build("player_ship", [M_HULL, M_HULL_DARK, M_CYAN, M_CYAN_HOT], player)


# ---------- Swarmer ----------
def swarmer(bm):
    prism(bm, list(reversed([(0, 0.38), (0.22, 0), (0, -0.28), (-0.22, 0)])), -0.08, 0.06, 0, inset=0.05, raise_top=0.05)
    for s in (1, -1):
        fin = [(s * 0.18, 0.06), (s * 0.46, -0.22), (s * 0.16, -0.12)]
        prism(bm, fin if s < 0 else list(reversed(fin)), -0.04, 0.02, 1)
    prism(bm, list(reversed([(0, 0.3), (0.07, 0.17), (0, 0.1), (-0.07, 0.17)])), 0.06, 0.14, 2)


swarm = build("swarmer", [M_RED_BODY, M_RED_DARK, M_RED_EYE], swarmer)


# ---------- Spinner ----------
def spinner(bm):
    prism(bm, regular(8, 0.9, math.pi / 8), -0.15, 0.12, 0, inset=0.16, raise_top=0.07)
    prism(bm, regular(8, 0.55, math.pi / 8), 0.19, 0.24, 1)
    prism(bm, regular(8, 0.36, math.pi / 8), 0.24, 0.32, 2, inset=0.08, raise_top=0.04)
    for k in range(4):
        a = k * math.pi / 2
        rot = Matrix.Rotation(a, 3, "Z")
        def rp(pts):
            return [tuple((rot @ Vector((x, y, 0)))[:2]) for x, y in pts]
        barrel = [(0.7, -0.09), (1.22, -0.09), (1.22, 0.09), (0.7, 0.09)]
        prism(bm, rp(barrel), -0.06, 0.1, 1)
        tip = [(1.2, -0.11), (1.32, -0.11), (1.32, 0.11), (1.2, 0.11)]
        prism(bm, rp(tip), -0.07, 0.11, 2)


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


def mirror_x(pts):
    """Halbe Kontur (x >= 0, von vorne nach hinten) zu geschlossener Kontur spiegeln."""
    return pts + [(-x, y) for x, y in reversed(pts) if x != 0]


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
    # Geschütz-Sockel (Positionen müssen zu heavy.tscn passen)
    for mx, my in ((1.5, -0.5), (-1.5, -0.5), (2.7, 0.3), (-2.7, 0.3)):
        prism(bm, [(mx + x, my + y) for x, y in regular(6, 0.55)], 0.15, 0.26, 1)
    # Triebwerke hinten + Bug-Lichter
    for sx in (1, -1):
        box(bm, sx * 1.2, 1.72, 0.55, 0.2, -0.1, 0.18, 2)
        box(bm, sx * 2.95, 0.72, 0.4, 0.16, -0.1, 0.14, 2)
        prism(bm, [(sx * 0.55, -1.55), (sx * 0.95, -1.3), (sx * 0.8, -1.2)][:: sx], 0.12, 0.2, 2)


hull = build("heavy_hull", [M_HEAVY_BODY, M_HEAVY_PLATE, M_HEAVY_GLOW, M_HEAVY_CORE], heavy_hull)


def heavy_turret(bm):
    # Nase/Rohre zeigen nach +Y (= Godot -Z), wird im Spiel per rotation.y auf den Spieler gedreht
    prism(bm, regular(8, 0.45, math.pi / 8), -0.05, 0.12, 0, inset=0.1, raise_top=0.08)
    prism(bm, [(-0.22, -0.3), (0.22, -0.3), (0.26, 0.15), (0, 0.3), (-0.26, 0.15)], 0.2, 0.32, 1)
    for sx in (0.1, -0.1):
        box(bm, sx, 0.5, 0.09, 0.55, 0.2, 0.29, 1)
        box(bm, sx, 0.8, 0.12, 0.08, 0.19, 0.3, 2)


turret = build("heavy_turret", [M_HEAVY_BODY, M_HEAVY_PLATE, M_HEAVY_GLOW], heavy_turret)

# ---------- Dasher (gelb): schmaler Pfeil, sticht in Linie ----------
M_DASH_BODY = get_mat("PD_DasherBody", (0.2, 0.17, 0.05), rough=0.5, metal=0.3)
M_DASH_GLOW = get_mat("PD_DasherGlow", (1.0, 0.85, 0.15), (1.0, 0.82, 0.12), 3.5)


def dasher(bm):
    prism(bm, mirror_x([(0, 0.8), (0.13, 0.25), (0.34, -0.42), (0.14, -0.3), (0, -0.45)]), -0.07, 0.06, 0, inset=0.04, raise_top=0.05)
    prism(bm, mirror_x([(0, 0.62), (0.05, 0.3), (0, 0.2)]), 0.1, 0.15, 1)
    for sx in (1, -1):
        box(bm, sx * 0.22, -0.4, 0.1, 0.1, -0.05, 0.07, 1)


dash_ob = build("dasher", [M_DASH_BODY, M_DASH_GLOW], dasher)


# ---------- Sniper (grün): Sockel mit langem Lauf ----------
M_SNIPE_BODY = get_mat("PD_SniperBody", (0.06, 0.15, 0.13), rough=0.5, metal=0.35)
M_SNIPE_PLATE = get_mat("PD_SniperPlate", (0.14, 0.26, 0.23), rough=0.45, metal=0.35)
M_SNIPE_GLOW = get_mat("PD_SniperGlow", (0.3, 1.0, 0.45), (0.25, 1.0, 0.4), 3.5)


def sniper(bm):
    prism(bm, regular(6, 0.48, math.pi / 6), -0.1, 0.1, 0, inset=0.1, raise_top=0.06)
    box(bm, 0, 0.62, 0.1, 0.95, 0.12, 0.22, 1)
    box(bm, 0, 1.08, 0.16, 0.08, 0.1, 0.24, 2)
    prism(bm, regular(4, 0.14, math.pi / 4), 0.2, 0.32, 2)
    for sx in (1, -1):
        prism(bm, [(sx * 0.4, 0.15), (sx * 0.62, -0.25), (sx * 0.36, -0.2)][:: sx], -0.06, 0.03, 1)


snipe_ob = build("sniper", [M_SNIPE_BODY, M_SNIPE_PLATE, M_SNIPE_GLOW], sniper)


# ---------- Splitter (violett): drei Kapseln um einen Kern ----------
M_SPLIT_BODY = get_mat("PD_SplitterBody", (0.16, 0.08, 0.22), rough=0.5, metal=0.3)
M_SPLIT_GLOW = get_mat("PD_SplitterGlow", (0.75, 0.3, 1.0), (0.7, 0.28, 1.0), 3.5)


def splitter(bm):
    prism(bm, regular(3, 0.32, math.pi / 2), -0.08, 0.1, 1, inset=0.06, raise_top=0.05)
    for k in range(3):
        a = math.pi / 2 + k * 2 * math.pi / 3
        cx, cy = math.cos(a) * 0.45, math.sin(a) * 0.45
        prism(bm, [(cx + x, cy + y) for x, y in regular(6, 0.27, a)], -0.1, 0.08, 0, inset=0.06, raise_top=0.05)
        prism(bm, [(cx + x, cy + y) for x, y in regular(6, 0.08, a)], 0.12, 0.18, 1)


split_ob = build("splitter", [M_SPLIT_BODY, M_SPLIT_GLOW], splitter)

all_models = [ship, swarm, spin, cap_off, cap_def, hull, turret, dash_ob, snipe_ob, split_ob]
for i, ob in enumerate(all_models):
    export(ob, 3 + i * 4)
print("exported:", [o.name for o in all_models])
