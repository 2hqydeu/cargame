# The starter car, take two: a 90s German sports coupe, after the user's references (an
# E36-style coupe: long hood sloping to a low nose, quad round headlights in a dark band
# across the front, a twin grille between them, a fast rear window, wide slim
# taillights, black bumper strips). Our own car: no badges or logos, and the grille is
# our own shape, not a copy of any maker's.
#
# Same frame as the first starter car, so the physics doesn't change: wheels at the same
# places (front axle y = 5.4, rear y = -5.1, 2.92 out, radius 1.15), the same wheel mesh
# (rim styles fit), the body inside the same collision boxes (CarConfig.Cars.Starter).
# 1 Blender unit = 1 stud; the car faces +Y (Roblox -Z), +X is its right, the ground is
# z = 0 and the origin is midway between the axles.
#
# Live Blender (MCP):  g = {"__file__": path, "__name__": "coupe"}; exec(open(path).read(), g)
#                      g["build"](); g["export"]()
import bpy, bmesh, math, os
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")

# The helpers (Mesh, materials, the wheel, splitting by color) come from the first car's
# script, so both cars share one wheel and one look.
_base_path = os.path.join(HERE, "build_starter_car.py")
base = {"__file__": _base_path, "__name__": "starter_car_lib"}
exec(open(_base_path).read(), base)
Mesh, material, wheel, split_by_color = base["Mesh"], base["material"], base["wheel"], base["split_by_color"]
COLORS = base["COLORS"]
COLORS["Indicator"] = (255, 160, 40)
COLORS["Fog"] = (255, 214, 90)
COLORS["Chrome"] = (196, 200, 208)

WHEEL_RADIUS, WHEEL_X = base["WHEEL_RADIUS"], base["WHEEL_X"]
FRONT_AXLE, REAR_AXLE = base["FRONT_AXLE"], base["REAR_AXLE"]
SCENE = "Coupe"

# --- the body: cross-sections from nose to tail ----------------------------------------
# y, bottom, shoulder (top of the side), deck (top in the middle), half width
STATIONS = [
    (8.84, 0.78, 1.36, 1.40, 3.30),   # the front bumper's face
    (8.72, 0.66, 1.56, 1.60, 3.44),   # the bumper's top edge, under the light band
    (8.56, 0.64, 2.24, 2.30, 3.50),   # the top of the nose (the light band sits here)
    (8.25, 0.64, 2.40, 2.48, 3.56),
    (7.40, 0.64, 2.60, 2.70, 3.60),   # the hood slopes gently down to the nose
    (5.40, 0.64, 2.82, 2.93, 3.62),   # front axle
    (2.75, 0.64, 2.97, 3.06, 3.62),   # windshield foot
    (-2.00, 0.64, 3.04, 3.12, 3.62),
    (-5.10, 0.64, 3.12, 3.20, 3.62),  # rear axle
    (-7.90, 0.66, 3.18, 3.24, 3.54),
    (-8.55, 0.76, 3.08, 3.14, 3.42),  # the trunk's back edge
    (-8.74, 0.82, 2.86, 2.92, 3.34),  # the tail panel (taillights)
    (-8.90, 0.86, 1.56, 1.60, 3.20),  # the rear bumper's face
]


def section(y, bottom, shoulder, deck, hw):
    """One cross-section, round from the middle of the floor: a tucked rocker, the side
    swelling slightly at the waist, a crisp shoulder, then the deck curving up to the
    middle."""
    half = [
        (hw - 0.4, bottom),
        (hw, bottom + 0.38),
        (hw + 0.05, bottom + 1.05),
        (hw, shoulder - 0.28),
        (hw - 0.16, shoulder),
        (hw - 0.75, deck - 0.03),
    ]
    right = [(x, y, z) for x, z in half]
    left = [(-x, y, z) for x, z in reversed(half)]
    return [(0, y, bottom)] + right + [(0, y, deck)] + left


def lower_body(m):
    loops = [[m.v(p) for p in section(*s)] for s in STATIONS]
    n = len(loops[0])
    for a, b in zip(loops, loops[1:]):
        for k in range(n):
            m.face([a[k], b[k], b[(k + 1) % n], a[(k + 1) % n]], "Paint")
    m.face(list(reversed(loops[0])), "Paint")
    m.face(loops[-1], "Paint")


def deck_at(y, column=2):
    """The body's height at y: the deck (column 3) or the shoulder (column 2)."""
    for a, b in zip(STATIONS, STATIONS[1:]):
        if b[0] <= y <= a[0]:
            t = (a[0] - y) / (a[0] - b[0])
            return a[column] + (b[column] - a[column]) * t
    return STATIONS[-1][column]


# --- the cabin -------------------------------------------------------------------------
# The cabin's sides lean in from the belt line (BELT_HALF out) to the roof (ROOF_HALF).
# A point on a side is (y, t): t = 0 on the belt line, 1 at the roof edge. Lines from the
# belt up to the roof (belt y, roof y) mark the windshield's edge, the A-pillar's back,
# the door glass's back, the small dark divider, the rear side window's top-back corner
# and the rear window's edge. The rear side window's back edge hooks forward at the
# bottom (KINK), the classic shape of a 90s German coupe's C-pillar.
WINDSHIELD = (3.95, 1.25)
A_BACK = (3.60, 0.97)
DOOR_BACK = (-1.10, -0.80)
QUARTER_FRONT = (-1.30, -1.00)
QUARTER_TOP = (-3.10, -1.75)
REAR_EDGE = (-5.05, -2.45)
KINK = [(-2.92, 0.0), (-3.38, 0.32)]  # the window's bottom-back corner: (y, t)
ROOF = 5.05
BELT_HALF = 3.26
ROOF_HALF = 2.42
WINDOW_TOP = 0.92  # how far up the side the glass reaches (a thin roof rail)


def side_point(side, y, t):
    zb = deck_at(y, 2) - 0.04
    x = BELT_HALF + (ROOF_HALF - BELT_HALF) * t
    return (side * x, y, zb + (ROOF - zb) * t)


def line_point(side, line, t):
    belt_y, roof_y = line
    return side_point(side, belt_y + (roof_y - belt_y) * t, t)


def cabin(m):
    T = WINDOW_TOP

    def poly(points, color):
        m.face([m.v(p) for p in points], color)

    for side in (-1, 1):
        L = lambda line, t: line_point(side, line, t)
        P = lambda y, t: side_point(side, y, t)
        k0, k1 = P(*KINK[0]), P(*KINK[1])
        k2 = L(QUARTER_TOP, T)
        poly([L(WINDSHIELD, 0), L(A_BACK, 0), L(A_BACK, 1), L(WINDSHIELD, 1)], "Paint")  # A-pillar
        poly([L(A_BACK, 0), L(DOOR_BACK, 0), L(DOOR_BACK, T), L(A_BACK, T)], "Glass")  # door glass
        poly([L(A_BACK, T), L(DOOR_BACK, T), L(DOOR_BACK, 1), L(A_BACK, 1)], "Paint")
        poly([L(DOOR_BACK, 0), L(QUARTER_FRONT, 0), L(QUARTER_FRONT, T), L(DOOR_BACK, T)], "Trim")  # divider
        poly([L(DOOR_BACK, T), L(QUARTER_FRONT, T), L(QUARTER_FRONT, 1), L(DOOR_BACK, 1)], "Paint")
        poly([L(QUARTER_FRONT, 0), k0, k1, k2, L(QUARTER_FRONT, T)], "Glass")  # rear side window
        poly([L(QUARTER_FRONT, T), k2, L(QUARTER_TOP, 1), L(QUARTER_FRONT, 1)], "Paint")
        # the C-pillar, fanned from its bottom-back corner (it wraps round the kink)
        r0 = L(REAR_EDGE, 0)
        for a, b in ((L(REAR_EDGE, 1), L(QUARTER_TOP, 1)), (L(QUARTER_TOP, 1), k2), (k2, k1), (k1, k0)):
            poly([r0, a, b], "Paint")
    # the roof, the windshield and the rear window (each with a thin painted strip on top)
    lines = [WINDSHIELD, A_BACK, DOOR_BACK, QUARTER_FRONT, QUARTER_TOP, REAR_EDGE]
    for a, b in zip(lines, lines[1:]):
        poly([line_point(-1, a, 1), line_point(1, a, 1), line_point(1, b, 1), line_point(-1, b, 1)], "Paint")
    for line in (WINDSHIELD, REAR_EDGE):
        poly([line_point(-1, line, 0), line_point(1, line, 0), line_point(1, line, WINDOW_TOP), line_point(-1, line, WINDOW_TOP)], "Glass")
        poly([line_point(-1, line, WINDOW_TOP), line_point(1, line, WINDOW_TOP), line_point(1, line, 1), line_point(-1, line, 1)], "Paint")


# --- the details -----------------------------------------------------------------------

def disc_y(m, cx, cz, r, y0, y1, segments, color, start=0.0):
    """A round lamp facing forward (along +Y), from y0 to y1."""
    a, b = [], []
    for s in range(segments):
        t = start + 2 * math.pi * s / segments
        x, z = cx + r * math.cos(t), cz + r * math.sin(t)
        a.append((x, y0, z))
        b.append((x, y1, z))
    m.prism(a, b, color)


def mirrored(fn):
    for side in (-1, 1):
        fn(side)


def box_x(m, side, x0, x1, y0, y1, z0, z1, color):
    """A box on one side of the car (x0, x1 measured outward from the middle)."""
    lo, hi = sorted((side * x0, side * x1))
    m.box((lo, y0, z0), (hi, y1, z1), color)


def details(m):
    # FRONT. A dark band across the top of the nose with two round lamps each side and a
    # twin grille in the middle; under it the bumper with a center intake, fog lights,
    # amber corner indicators and a black lip.
    m.box((-3.3, 8.55, 1.6), (3.3, 8.76, 2.25), "Trim")
    def front(side):
        for cx, r in ((2.6, 0.31), (1.82, 0.28)):
            disc_y(m, side * cx, 1.93, r + 0.05, 8.74, 8.78, 12, "Chrome", start=math.pi / 12)
            disc_y(m, side * cx, 1.93, r, 8.76, 8.81, 12, "Headlight", start=math.pi / 12)
        box_x(m, side, 0.14, 0.9, 8.74, 8.80, 1.70, 2.18, "Chrome")  # grille surround
        box_x(m, side, 0.22, 0.82, 8.79, 8.81, 1.76, 2.12, "Trim")
        box_x(m, side, 2.05, 2.62, 8.80, 8.87, 0.98, 1.18, "Fog")
        box_x(m, side, 2.8, 3.24, 8.78, 8.86, 1.24, 1.38, "Indicator")
    mirrored(front)
    m.box((-1.3, 8.80, 0.94), (1.3, 8.87, 1.24), "Trim")   # intake
    m.box((-3.0, 8.30, 0.64), (3.0, 8.95, 0.82), "Trim")   # lip
    m.box((-2.7, 8.82, 1.24), (2.7, 8.88, 1.34), "Trim")  # bumper strip

    # SIDES. A black strip along the doors, black sills between the wheels, mirrors at
    # the foot of the windshield, a door handle.
    def side_bits(side):
        box_x(m, side, 3.56, 3.70, -3.55, 3.85, 1.52, 1.70, "Trim")
        box_x(m, side, 3.42, 3.66, -3.55, 3.85, 0.66, 0.92, "Trim")
        m.prism([(side * 3.1, 3.58, 3.0), (side * 3.1, 3.98, 3.0), (side * 3.1, 3.90, 3.42), (side * 3.1, 3.62, 3.42)],
                [(side * 3.78, 3.68, 3.04), (side * 3.78, 4.00, 3.04), (side * 3.78, 3.94, 3.36), (side * 3.78, 3.72, 3.36)], "Paint")
        box_x(m, side, 3.60, 3.68, -0.55, -0.05, 2.55, 2.68, "Trim")
    mirrored(side_bits)

    # REAR. Wide slim taillights on the tail panel, a small lip on the trunk, the plate
    # and a black diffuser in the bumper, twin exhaust tips on the left.
    def rear(side):
        box_x(m, side, 0.95, 3.32, -8.86, -8.68, 2.30, 2.74, "Taillight")
        box_x(m, side, 0.95, 3.32, -8.87, -8.70, 2.22, 2.30, "Trim")
        box_x(m, side, 2.6, 3.32, -8.88, -8.70, 2.40, 2.56, "Indicator")
    mirrored(rear)
    m.box((-0.95, -8.84, 2.30), (0.95, -8.70, 2.74), "Trim")      # between the lights
    m.prism([(-3.2, -8.2, 3.18), (-3.2, -8.6, 3.06), (-3.2, -8.68, 3.30), (-3.2, -8.42, 3.34)],
            [(3.2, -8.2, 3.18), (3.2, -8.6, 3.06), (3.2, -8.68, 3.30), (3.2, -8.42, 3.34)], "Paint")  # trunk lip, a wedge on the deck
    m.box((-1.05, -8.97, 1.02), (1.05, -8.86, 1.48), "Trim")      # plate
    m.box((-3.0, -9.05, 0.66), (3.0, -8.4, 0.86), "Trim")         # diffuser
    exhaust(m)


def exhaust(m):
    for x in (-2.15, -1.6):  # (the driver's side, -X)
        a, b = [], []
        for s in range(10):
            t = 2 * math.pi * s / 10
            a.append((x + 0.16 * math.cos(t), -8.75, 0.84 + 0.16 * math.sin(t)))
            b.append((x + 0.16 * math.cos(t), -9.12, 0.84 + 0.16 * math.sin(t)))
        m.prism(a, b, "Chrome")


def cut_wheel_arches(obj, collection, radius=WHEEL_RADIUS + 0.2):
    """Round notches over the wheels, dark inside."""
    cutters = []
    for y in (FRONT_AXLE, REAR_AXLE):
        for side in (-1, 1):
            m = Mesh()
            m.disc(radius, 2.0, 4.2, 16, (0, y, WHEEL_RADIUS + 0.05), side, "Well", start=math.pi / 16)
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


# --- build -----------------------------------------------------------------------------

def fresh_scene():
    scene = bpy.data.scenes.get(SCENE) or bpy.data.scenes.new(SCENE)
    bpy.context.window.scene = scene
    for obj in list(scene.objects):
        me = obj.data if obj.type == "MESH" else None
        bpy.data.objects.remove(obj)
        if me and me.users == 0:
            bpy.data.meshes.remove(me)
    for name in ("CoupeCar", "CoupePreview"):
        col = bpy.data.collections.get(name) or bpy.data.collections.new(name)
        if col.name not in scene.collection.children:
            scene.collection.children.link(col)
    return scene


def preview_stage(scene, collection):
    m = Mesh()
    m.box((-60, -60, -0.2), (60, 60, 0), "Trim")
    m.make("Ground", collection)
    # a 5-stud player for scale, beside the driver's door
    m = Mesh()
    m.box((-5.6, -0.5, 0), (-4.6, 0.5, 5.0), "RimBack")
    m.make("PlayerForScale", collection)
    sun = bpy.data.lights.new("CoupeSun", "SUN")
    sun.energy = 3.5
    sun.angle = 0.2
    s = bpy.data.objects.new("CoupeSun", sun)
    s.rotation_euler = (math.radians(50), 0, math.radians(35))
    collection.objects.link(s)
    world = scene.world or bpy.data.worlds.new("CoupeWorld")
    scene.world = world
    try:
        world.use_nodes = True
    except Exception:
        pass
    bg = next((n for n in world.node_tree.nodes if n.type == "BACKGROUND"), None)
    if bg:
        bg.inputs[0].default_value = (0.55, 0.62, 0.72, 1)
        bg.inputs[1].default_value = 0.9


def join_into(body, extra):
    """Adds extra's faces (with their materials) to body, and removes extra."""
    names = [mt.name for mt in body.data.materials]
    for mt in extra.data.materials:
        if mt.name not in names:
            body.data.materials.append(mt)
            names.append(mt.name)
    remap = [names.index(mt.name) for mt in extra.data.materials]
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm2 = bmesh.new()
    bm2.from_mesh(extra.data)
    for f in bm2.faces:
        f.material_index = remap[f.material_index]
    tmp = bpy.data.meshes.new("tmp")
    bm2.to_mesh(tmp)
    bm2.free()
    bm.from_mesh(tmp)
    bm.to_mesh(body.data)
    bm.free()
    bpy.data.meshes.remove(tmp)
    me = extra.data
    bpy.data.objects.remove(extra)
    bpy.data.meshes.remove(me)


def build(details_fn=details):
    scene = fresh_scene()
    car = bpy.data.collections["CoupeCar"]
    prev = bpy.data.collections["CoupePreview"]
    m = Mesh()
    lower_body(m)
    body = m.make("CoupeBody", car)
    cut_wheel_arches(body, car)
    extra = Mesh()
    cabin(extra)
    if details_fn:
        details_fn(extra)
    join_into(body, extra.make("CoupeExtra", car))
    parts = split_by_color(body, car)
    wheels = []
    for (y, side, name) in ((FRONT_AXLE, 1, "Wheel_"), (FRONT_AXLE, -1, "CoupeFL_"), (REAR_AXLE, 1, "CoupeRR_"), (REAR_AXLE, -1, "CoupeRL_")):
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


def export(objects=None, name="Coupe"):
    objects = objects or build.parts
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    path = os.path.join(OUT, name + ".fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, global_scale=0.01, apply_unit_scale=True,
                             axis_forward="-Z", axis_up="Y", mesh_smooth_type="OFF", use_triangles=True,
                             bake_space_transform=True, path_mode="STRIP", add_leaf_bones=False)
    print("wrote", path, os.path.getsize(path))
    return path


def render_previews(prefix="coupe_v1"):
    """Front three-quarter, side and rear three-quarter shots into CarArt/, for the user."""
    scene = bpy.data.scenes[SCENE]
    cam_data = bpy.data.cameras.get("CoupeCam") or bpy.data.cameras.new("CoupeCam")
    cam_data.lens = 45
    cam = bpy.data.objects.get("CoupeCam") or bpy.data.objects.new("CoupeCam", cam_data)
    if cam.name not in scene.collection.objects:
        scene.collection.objects.link(cam)
    scene.camera = cam
    scale = bpy.data.objects.get("PlayerForScale")
    if scale:
        scale.hide_render = True
    try:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    target = Vector((0, 0, 2.1))
    paths = []
    for name, eye in (("front", Vector((15, 21, 6.5))), ("side", Vector((26, 0.5, 3.4))), ("rear", Vector((-16, -20, 7)))):
        cam.location = eye
        cam.rotation_euler = (target - eye).to_track_quat("-Z", "Y").to_euler()
        path = os.path.join(HERE, f"{prefix}_{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True, scene=scene.name)
        paths.append(path)
    return paths
