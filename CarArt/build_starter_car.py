# The starter car: a clean low-poly sedan, after the user's purple reference.
# 1 Blender unit = 1 stud. The car faces +Y (Roblox -Z after export), +X is its right,
# the ground is z = 0 and the origin is midway between the axles.
#
# Every piece of one color is one mesh, named Car_<Color> (Car_Paint, Car_Glass...), so
# the game sets colors in code and paint is just Car_Paint's color. One wheel is exported
# (Wheel_Tire, Wheel_Rim, Wheel_RimBack, at the front right); the game places all four.
#
# Live Blender (MCP):  exec(open(path).read(), {"__file__": path}); build(); export()
# Headless:  blender -b --factory-startup --python CarArt/build_starter_car.py
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")
SCENE = "StarterCar"

COLORS = {
    "Paint": (104, 58, 176),
    "Glass": (20, 22, 30),
    "Trim": (36, 36, 40),
    "Headlight": (246, 244, 232),
    "Taillight": (206, 34, 40),
    "Well": (16, 16, 18),
    "Tire": (30, 30, 33),
    "Rim": (200, 202, 208),
    "RimBack": (58, 60, 66),
}

# The numbers the game needs too (CarConfig reads the same ones).
WHEEL_RADIUS = 1.15
WHEEL_WIDTH = 1.06
FRONT_AXLE = 5.4
REAR_AXLE = -5.1
WHEEL_X = 2.92
HALF_W = 3.5


def lin(c):
    c = c / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    rgb = [lin(v) for v in COLORS[name]]
    m.diffuse_color = (*rgb, 1)
    try:
        m.use_nodes = True
    except Exception:
        pass
    tree = m.node_tree
    if tree:
        bsdf = next((n for n in tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            bsdf = tree.nodes.new("ShaderNodeBsdfPrincipled")
            out = next((n for n in tree.nodes if n.type == "OUTPUT_MATERIAL"), None) or tree.nodes.new("ShaderNodeOutputMaterial")
            tree.links.new(bsdf.outputs[0], out.inputs[0])
        bsdf.inputs["Base Color"].default_value = (*rgb, 1)
        bsdf.inputs["Roughness"].default_value = 0.35 if name in ("Paint", "Glass") else 0.6
        if name in ("Headlight", "Taillight"):
            for key in ("Emission Color", "Emission"):
                if key in bsdf.inputs:
                    bsdf.inputs[key].default_value = (*rgb, 1)
                    break
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = 1.5
    return m


class Mesh:
    """Faces with a color each, turned into one object."""

    def __init__(self):
        self.verts = []
        self.faces = []  # (indices, color)

    def v(self, p):
        self.verts.append(Vector(p))
        return len(self.verts) - 1

    def face(self, idx, color):
        self.faces.append((list(idx), color))

    def box(self, lo, hi, color, turn=None, pivot=(0, 0, 0)):
        (x0, y0, z0), (x1, y1, z1) = lo, hi
        corners = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0),
                   (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
        if turn is not None:
            pv = Vector(pivot)
            corners = [tuple(turn @ (Vector(c) - pv) + pv) for c in corners]
        i = [self.v(c) for c in corners]
        for f in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            self.face([i[k] for k in f], color)

    def prism(self, a, b, color):
        """Two matching loops of points joined into a closed solid."""
        ia = [self.v(p) for p in a]
        ib = [self.v(p) for p in b]
        n = len(a)
        for k in range(n):
            self.face([ia[k], ia[(k + 1) % n], ib[(k + 1) % n], ib[k]], color)
        self.face(ia, color)
        self.face(list(reversed(ib)), color)

    def lathe(self, profile, segments, center, side, color, start=0.0):
        """Spins (r, x) points round the X axis; x is outward for side = +1."""
        cx, cy, cz = center
        rings = []
        for s in range(segments):
            t = start + 2 * math.pi * s / segments
            rings.append([self.v((cx + x * side, cy + r * math.cos(t), cz + r * math.sin(t))) for r, x in profile])
        n = len(profile)
        for s in range(segments):
            a, b = rings[s], rings[(s + 1) % segments]
            for k in range(n):
                self.face([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]], color)

    def disc(self, r, x0, x1, segments, center, side, color, start=0.0):
        cx, cy, cz = center
        a, b = [], []
        for s in range(segments):
            t = start + 2 * math.pi * s / segments
            y, z = cy + r * math.cos(t), cz + r * math.sin(t)
            a.append((cx + x0 * side, y, z))
            b.append((cx + x1 * side, y, z))
        self.prism(a, b, color)

    def make(self, name, collection):
        me = bpy.data.meshes.new(name)
        bm = bmesh.new()
        bv = [bm.verts.new(p) for p in self.verts]
        bm.verts.ensure_lookup_table()
        colors = sorted({c for _, c in self.faces})
        for idx, color in self.faces:
            try:
                f = bm.faces.new([bv[i] for i in idx])
            except ValueError:
                continue
            f.material_index = colors.index(color)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        for c in colors:
            me.materials.append(material(c))
        for p in me.polygons:
            p.use_smooth = False
        obj = bpy.data.objects.new(name, me)
        collection.objects.link(obj)
        return obj


# --- the body -------------------------------------------------------------------------

def section(y, top, bottom, hw):
    """A cross-section of the lower body: flat top, a shoulder chamfer, straight
    sides, a chamfered bottom."""
    crease = top - 0.5
    return [(-hw + 0.3, y, bottom), (hw - 0.3, y, bottom), (hw, y, bottom + 0.35), (hw, y, crease),
            (hw - 0.32, y, top), (-hw + 0.32, y, top), (-hw, y, crease), (-hw, y, bottom + 0.35)]


STATIONS = [  # y, top, bottom, half width (nose to tail)
    (8.55, 2.35, 0.95, 3.3),
    (8.25, 2.65, 0.75, HALF_W),
    (3.0, 2.95, 0.75, HALF_W),
    (-4.4, 3.05, 0.75, HALF_W),
    (-8.05, 3.05, 0.75, HALF_W),
    (-8.5, 2.75, 0.95, 3.3),
]


def top_at(y):
    for (ya, ta, _, _), (yb, tb, _, _) in zip(STATIONS, STATIONS[1:]):
        if yb <= y <= ya:
            return ta + (tb - ta) * (ya - y) / (ya - yb)
    return STATIONS[-1][1]


def lower_body(m):
    loops = [[m.v(p) for p in section(*s)] for s in STATIONS]
    n = len(loops[0])
    for a, b in zip(loops, loops[1:]):
        for k in range(n):
            m.face([a[k], b[k], b[(k + 1) % n], a[(k + 1) % n]], "Paint")
    m.face(list(reversed(loops[0])), "Paint")
    m.face(loops[-1], "Paint")


# Each column runs from the belt line up the side of the cabin to the roof: the
# windshield's edge, the A-pillar's back, the front window's back, the B-pillar's back,
# the rear window's front, the back window's edge. Strips 1 and 3 are glass.
COLUMNS = [(3.0, 1.0), (2.5, 0.72), (-0.5, -0.62), (-0.95, -1.0), (-3.55, -2.72), (-4.4, -3.05)]
ROOF = 5.0
BELT_HALF = HALF_W - 0.36
ROOF_HALF = 2.62
WINDOW_TOP = 0.84  # how far up the side the glass reaches


def cabin(m):
    cols = []
    for belt_y, roof_y in COLUMNS:
        col = {}
        for side in (-1, 1):
            zb = top_at(belt_y) - 0.08
            belt = (side * BELT_HALF, belt_y, zb)
            roof = (side * ROOF_HALF, roof_y, ROOF)
            mid = tuple(b + (r - b) * WINDOW_TOP for b, r in zip(belt, roof))
            col[side] = (m.v(belt), m.v(mid), m.v(roof))
        cols.append(col)
    last = len(cols) - 1
    for k in range(last):
        a, b = cols[k], cols[k + 1]
        glass = "Glass" if k in (1, 3) else "Paint"
        for side in (-1, 1):
            (b0, m0, r0), (b1, m1, r1) = a[side], b[side]
            m.face([b0, b1, m1, m0], glass)
            m.face([m0, m1, r1, r0], "Paint")
        m.face([a[-1][2], a[1][2], b[1][2], b[-1][2]], "Paint")  # roof
        m.face([a[-1][0], b[-1][0], b[1][0], a[1][0]], "Paint")  # floor (hidden in the body)
    for k in (0, last):  # windshield and back window, with a painted strip on top
        c = cols[k]
        m.face([c[-1][0], c[1][0], c[1][1], c[-1][1]], "Glass")
        m.face([c[-1][1], c[1][1], c[1][2], c[-1][2]], "Paint")


def details(m):
    # headlights and taillights: thin strips at the corners, standing proud of the body
    for side in (-1, 1):
        x0, x1 = sorted((side * 1.95, side * 3.02))
        m.box((x0, 8.3, 1.78), (x1, 8.66, 2.08), "Headlight")
        x0, x1 = sorted((side * 1.75, side * 3.05))
        m.box((x0, -8.62, 2.02), (x1, -8.3, 2.4), "Taillight")
    m.box((-1.7, 8.3, 1.62), (1.7, 8.64, 1.98), "Trim")  # grille
    m.box((-1.2, -8.6, 1.4), (1.2, -8.38, 1.9), "Trim")  # plate recess
    # dark lips under the bumpers and along the sills
    m.box((-3.2, 7.9, 0.88), (3.2, 8.72, 1.18), "Trim")
    m.box((-3.2, -8.68, 0.88), (3.2, -7.9, 1.18), "Trim")
    for side in (-1, 1):
        x0, x1 = sorted((side * 3.38, side * 3.56))
        m.box((x0, -3.6, 0.8), (x1, 3.8, 1.12), "Trim")
    # mirrors at the foot of the A-pillars
    for side in (-1, 1):
        x0, x1 = sorted((side * 2.95, side * 3.62))
        m.box((x0, 2.3, 3.02), (x1, 2.72, 3.42), "Paint")
    # a small ducktail on the trunk
    a = [(-3.0, -7.35, 2.95), (3.0, -7.35, 2.95)]
    m.prism([(-3.0, -7.35, 2.95), (-3.0, -8.08, 2.95), (-3.0, -8.08, 3.36), (-3.0, -7.35, 3.1)],
            [(3.0, -7.35, 2.95), (3.0, -8.08, 2.95), (3.0, -8.08, 3.36), (3.0, -7.35, 3.1)], "Paint")


def cut_wheel_arches(obj, collection):
    """Notch the body over each wheel: a 10-sided arch, dark inside."""
    cutters = []
    for y in (FRONT_AXLE, REAR_AXLE):
        for side in (-1, 1):
            m = Mesh()
            m.disc(WHEEL_RADIUS + 0.3, HALF_W - 1.55, HALF_W + 0.4, 10, (0, y, WHEEL_RADIUS), side, "Well", start=math.pi / 10)
            cutters.append(m.make("Cutter", collection))
    if "Well" not in [mt.name for mt in obj.data.materials]:
        obj.data.materials.append(material("Well"))
    for c in cutters:
        mod = obj.modifiers.new("Arch", "BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.solver = "EXACT"
        try:
            mod.material_mode = "TRANSFER"
        except Exception:
            pass
        mod.object = c
    dg = bpy.context.evaluated_depsgraph_get()
    new = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    obj.modifiers.clear()
    old = obj.data
    obj.data = new
    bpy.data.meshes.remove(old)
    for c in cutters:
        me = c.data
        bpy.data.objects.remove(c)
        bpy.data.meshes.remove(me)


# --- the wheel ------------------------------------------------------------------------

TIRE = [(0.74, -0.5), (1.0, -0.53), (WHEEL_RADIUS, -0.4), (WHEEL_RADIUS, 0.4), (1.0, 0.53), (0.74, 0.5)]
LIP = [(0.6, 0.39), (0.76, 0.39), (0.76, 0.47), (0.6, 0.47)]


def wheel(center, side):
    tire, rim, back = Mesh(), Mesh(), Mesh()
    tire.lathe(TIRE, 16, center, side, "Tire")
    rim.lathe(LIP, 16, center, side, "Rim")
    rim.disc(0.2, 0.34, 0.49, 8, center, side, "Rim")
    cx, cy, cz = center
    for s in range(6):  # six spokes
        t = 2 * math.pi * s / 6
        turn = Matrix.Rotation(t, 3, "X")
        lo = (cx + min(0.36 * side, 0.45 * side), cy - 0.07, cz + 0.12)
        hi = (cx + max(0.36 * side, 0.45 * side), cy + 0.07, cz + 0.66)
        rim.box(lo, hi, "Rim", turn, center)
    back.disc(0.75, -0.36, 0.33, 16, center, side, "RimBack")
    return tire, rim, back


# --- rim styles (the Rims mod) --------------------------------------------------------
# Each style replaces Wheel_Rim; the tire and the dark back disc stay. All face +X at the
# front-right wheel, like the stock rim, so the game places them the same way.

def rim_style(style, center, side=1):
    m = Mesh()
    cx, cy, cz = center
    if style == "FiveSpoke":
        m.lathe(LIP, 20, center, side, "Rim")
        m.disc(0.24, 0.35, 0.5, 10, center, side, "Rim")
        for s in range(5):
            turn = Matrix.Rotation(2 * math.pi * s / 5, 3, "X")
            m.box((cx + 0.37 * side, cy - 0.13, cz + 0.16), (cx + 0.46 * side, cy + 0.13, cz + 0.66), "Rim", turn, center)
    elif style == "Mesh":
        m.lathe(LIP, 20, center, side, "Rim")
        m.lathe([(0.3, 0.4), (0.36, 0.4), (0.36, 0.46), (0.3, 0.46)], 16, center, side, "Rim")
        m.disc(0.16, 0.36, 0.49, 8, center, side, "Rim")
        for s in range(12):
            turn = Matrix.Rotation(2 * math.pi * s / 12, 3, "X")
            m.box((cx + 0.39 * side, cy - 0.035, cz + 0.12), (cx + 0.45 * side, cy + 0.035, cz + 0.66), "Rim", turn, center)
    elif style == "DeepDish":
        m.lathe([(0.5, 0.42), (0.77, 0.42), (0.77, 0.5), (0.5, 0.5)], 20, center, side, "Rim")  # the wide lip
        m.lathe([(0.47, 0.24), (0.52, 0.24), (0.52, 0.46), (0.47, 0.46)], 20, center, side, "Rim")  # the dish wall
        m.disc(0.16, 0.22, 0.36, 8, center, side, "Rim")
        for s in range(6):
            turn = Matrix.Rotation(2 * math.pi * s / 6, 3, "X")
            m.box((cx + 0.24 * side, cy - 0.06, cz + 0.1), (cx + 0.31 * side, cy + 0.06, cz + 0.5), "Rim", turn, center)
    elif style == "Turbine":
        # wide blades twisted like a fan's, with the dark back showing between them (a
        # solid face with small vanes read as a plain disc)
        m.lathe(LIP, 20, center, side, "Rim")
        m.disc(0.2, 0.36, 0.52, 10, center, side, "Rim")
        for s in range(10):
            a = 2 * math.pi * s / 10
            turn = Matrix.Rotation(a, 3, "X") @ Matrix.Rotation(math.radians(38), 3, "Z")
            m.box((cx + 0.4 * side, cy - 0.11, cz + 0.17), (cx + 0.45 * side, cy + 0.11, cz + 0.64), "Rim", turn, center)
    return m


RIM_STYLES = ["FiveSpoke", "Mesh", "DeepDish", "Turbine"]


def build_rims():
    """The rim styles at the front-right wheel (for export), and a row of them beside the
    car to look at."""
    car = bpy.data.collections["Car"]
    prev = bpy.data.collections["Preview"]
    rims = []
    for i, style in enumerate(RIM_STYLES):
        rims.append(rim_style(style, (WHEEL_X, FRONT_AXLE, WHEEL_RADIUS)).make("Rim_" + style, car))
        # a whole wheel per style, in a row to the right of the car, for the look render
        c = (WHEEL_X + 6, -4.5 + i * 3.0, WHEEL_RADIUS)
        tire, _, back = wheel(c, 1)
        tire.make("PreviewTire_" + style, prev)
        back.make("PreviewBack_" + style, prev)
        rim_style(style, c).make("PreviewRim_" + style, prev)
    for o in rims:
        print("rim", o.name, len(o.data.polygons), "faces, center",
              tuple(round(v, 3) for v in (sum((o.matrix_world @ Vector(b) for b in o.bound_box), Vector()) / 8)),
              "size", tuple(round(d, 3) for d in o.dimensions))
    build_rims.parts = rims
    return rims


def export_rims(objects=None):
    objects = objects or build_rims.parts
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    path = os.path.join(OUT, "RimPack.fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, global_scale=0.01, apply_unit_scale=True,
                             axis_forward="-Z", axis_up="Y", mesh_smooth_type="OFF", use_triangles=True,
                             bake_space_transform=True, path_mode="STRIP", add_leaf_bones=False)
    print("wrote", path, os.path.getsize(path))
    return path


# --- build and export -----------------------------------------------------------------

def fresh_scene():
    scene = bpy.data.scenes.get(SCENE) or bpy.data.scenes.new(SCENE)
    bpy.context.window.scene = scene
    for obj in list(scene.objects):
        me = obj.data if obj.type == "MESH" else None
        bpy.data.objects.remove(obj)
        if me and me.users == 0:
            bpy.data.meshes.remove(me)
    for name in ("Car", "Preview"):
        col = bpy.data.collections.get(name)
        if col is None:
            col = bpy.data.collections.new(name)
        if col.name not in scene.collection.children:
            scene.collection.children.link(col)
    return scene


def split_by_color(obj, collection):
    """One object per material: Car_Paint, Car_Glass..."""
    out = []
    me = obj.data
    for i, mat in enumerate(me.materials):
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index != i], context="FACES")
        if not bm.faces:
            bm.free()
            continue
        for f in bm.faces:
            f.material_index = 0
        part = bpy.data.meshes.new("Car_" + mat.name)
        bm.to_mesh(part)
        bm.free()
        part.materials.append(mat)
        o = bpy.data.objects.new("Car_" + mat.name, part)
        collection.objects.link(o)
        out.append(o)
    bpy.data.objects.remove(obj)
    bpy.data.meshes.remove(me)
    return out


def preview_stage(scene, collection):
    m = Mesh()
    m.box((-60, -60, -0.2), (60, 60, 0), "Trim")
    m.make("Ground", collection)
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 3.5
    sun.angle = 0.2
    s = bpy.data.objects.new("Sun", sun)
    s.rotation_euler = (math.radians(50), 0, math.radians(35))
    collection.objects.link(s)
    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    try:
        world.use_nodes = True
    except Exception:
        pass
    bg = next((n for n in world.node_tree.nodes if n.type == "BACKGROUND"), None)
    if bg:
        bg.inputs[0].default_value = (0.55, 0.62, 0.72, 1)
        bg.inputs[1].default_value = 0.9


def build():
    scene = fresh_scene()
    car = bpy.data.collections["Car"]
    prev = bpy.data.collections["Preview"]
    m = Mesh()
    lower_body(m)
    body = m.make("Body", car)
    cut_wheel_arches(body, car)
    # the cabin and details join the notched body before it splits by color
    extra = Mesh()
    cabin(extra)
    details(extra)
    ex = extra.make("Extra", car)
    bm = bmesh.new()
    bm.from_mesh(body.data)
    names = [mt.name for mt in body.data.materials]
    for mt in ex.data.materials:
        if mt.name not in names:
            body.data.materials.append(mt)
            names.append(mt.name)
    remap = [names.index(mt.name) for mt in ex.data.materials]
    bm2 = bmesh.new()
    bm2.from_mesh(ex.data)
    for f in bm2.faces:
        f.material_index = remap[f.material_index]
    tmp = bpy.data.meshes.new("tmp")
    bm2.to_mesh(tmp)
    bm2.free()
    bm.from_mesh(tmp)
    bm.to_mesh(body.data)
    bm.free()
    bpy.data.meshes.remove(tmp)
    me = ex.data
    bpy.data.objects.remove(ex)
    bpy.data.meshes.remove(me)
    parts = split_by_color(body, car)
    # the exported wheel (front right) and three more for the preview
    wheels = []
    for (y, side, name) in ((FRONT_AXLE, 1, "Wheel_"), (FRONT_AXLE, -1, "PreviewFL_"), (REAR_AXLE, 1, "PreviewRR_"), (REAR_AXLE, -1, "PreviewRL_")):
        tire, rim, back = wheel((side * WHEEL_X, y, WHEEL_RADIUS), side)
        col = car if name == "Wheel_" else prev
        objs = [tire.make(name + "Tire", col), rim.make(name + "Rim", col), back.make(name + "RimBack", col)]
        if name == "Wheel_":
            wheels = objs
    preview_stage(scene, prev)
    build.parts = parts + wheels
    for o in build.parts:
        print("mesh", o.name, len(o.data.polygons), "faces, center",
              tuple(round(v, 3) for v in (sum((o.matrix_world @ Vector(b) for b in o.bound_box), Vector()) / 8)),
              "size", tuple(round(d, 3) for d in o.dimensions))
    return build.parts


def export(objects=None):
    objects = objects or build.parts
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    path = os.path.join(OUT, "StarterCar.fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, global_scale=0.01, apply_unit_scale=True,
                             axis_forward="-Z", axis_up="Y", mesh_smooth_type="OFF", use_triangles=True,
                             bake_space_transform=True, path_mode="STRIP", add_leaf_bones=False)
    print("wrote", path, os.path.getsize(path))
    return path


if __name__ == "__main__":
    export(build())
