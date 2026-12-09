# Body kit parts for the starter coupe (the user chose mix-and-match parts, 2026-12-09).
# Each option of each kit mod is its own set of meshes, shaped on the coupe's body
# (CarArt/build_coupe.py's body_x / body_top), named Kit_<Mod>_<Value>_<Color>, all
# exported in one pack (CoupeKit.fbx). write_manifest() writes src/shared/CarKits/Coupe.lua,
# which the coupe's manifest reads: CarBuilder adds the pieces of the options fitted.
# Looks only: none of it touches the physics.
#
# Live Blender (MCP):  g = {"__file__": path, "__name__": "kit"}; exec(open(path).read(), g)
#                      g["build_kit"](); g["render_combos"](); g["export_kit"](); g["write_manifest"]()
import bpy, math, os
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
_coupe_path = os.path.join(HERE, "build_coupe.py")
coupe = {"__file__": _coupe_path, "__name__": "coupe_lib"}
exec(open(_coupe_path).read(), coupe)
Mesh, rounded_box, disc = coupe["Mesh"], coupe["rounded_box"], coupe["disc"]
body_x, body_top, top_z = coupe["body_x"], coupe["body_top"], coupe["top_z"]
COLORS = coupe["COLORS"]
COLORS.update({"Carbon": (34, 35, 40), "Tow": (214, 36, 36)})
FRONT_AXLE, REAR_AXLE, WHEEL_RADIUS = coupe["FRONT_AXLE"], coupe["REAR_AXLE"], coupe["WHEEL_RADIUS"]
ARCH = WHEEL_RADIUS + 0.16  # (the body's arch cut)
COLLECTION = "CoupeKit"


def solid(m, rows, color):
    """Rows of matching point loops joined into a closed solid (ends capped)."""
    ids = m.grid(rows, lambda i, j: color, close=True)
    for row, flip in ((ids[0], True), (ids[-1], False)):
        c = m.v(sum((m.verts[i] for i in row), Vector()) / len(row))
        for j in range(len(row)):
            a, b = row[j], row[(j + 1) % len(row)]
            m.face([a, b, c] if not flip else [b, a, c], color)


def across(xs, section):
    """A solid swept across the car: section(x) gives a loop of (y, z) at each x."""
    return [[(x, y, z) for y, z in section(x)] for x in xs]


def span(a, b, n):
    return [a + (b - a) * i / n for i in range(n + 1)]


def deck(y, x=0.0):
    return body_top(y, x)


# --- FRONT -----------------------------------------------------------------------------

def front_lip(m, width=3.12, reach=0.3, z=(0.36, 0.45)):
    def section(x):
        yf = 8.66 + reach - (abs(x) / width) ** 4 * 0.55
        yb = yf - 0.6
        return [(yb, z[1]), (yf, z[1] - 0.03), (yf + 0.02, (z[0] + z[1]) / 2), (yf, z[0]), (yb + 0.05, z[0])]
    solid(m, across(span(-width, width, 16), section), "Trim")


def splitter(m):
    front_lip(m, width=3.3, reach=0.55, z=(0.32, 0.38))
    for side in (-1, 1):  # end plates and struts
        rounded_box(m, (side * 3.22, 8.75, 0.45), (0.04, 0.5, 0.2), "Trim", 0.015)
        rounded_box(m, (side * 1.3, 8.85, 0.45), (0.05, 0.08, 0.16), "Trim", 0.015)


def canards(m):
    splitter(m)
    for side in (-1, 1):
        for z, length in ((1.02, 0.52), (1.3, 0.42)):
            turn = Matrix.Rotation(math.radians(-28 * side), 3, "Z") @ Matrix.Rotation(math.radians(12 * side), 3, "Y")
            rounded_box(m, (side * 3.12, 8.4, z), (length, 0.3, 0.035), "Trim", 0.012, turn)


# --- SIDES -----------------------------------------------------------------------------

def skirts(m, aero=False):
    for side in (-1, 1):
        rows = []
        for y in span(3.85, -3.55, 12):
            xi, xo = body_x(y, 0.55) - 0.18, body_x(y, 0.62) + 0.1
            loop = [(xi, 0.64), (xo, 0.6), (xo + 0.02, 0.42), (xo - 0.06, 0.32), (xi, 0.32)]
            rows.append([(side * x, y, z) for x, z in loop])
        solid(m, rows, "Paint")
        if aero:  # a black blade under it, standing out further
            rows = []
            for y in span(3.75, -3.45, 12):
                xo = body_x(y, 0.62) + 0.1
                loop = [(xo - 0.1, 0.34), (xo + 0.18, 0.3), (xo + 0.18, 0.27), (xo - 0.1, 0.27)]
                rows.append([(side * x, y, z) for x, z in loop])
            solid(m, rows, "Trim")


# --- REAR ------------------------------------------------------------------------------

def diffuser(m, race=False):
    w, y0, y1, z0 = (2.8, -8.0, -9.35, 0.36) if race else (2.5, -8.1, -9.0, 0.4)
    rounded_box(m, (0, (y0 + y1) / 2, z0 + 0.03), (2 * w, y0 - y1, 0.06), "Trim", 0.02)
    count = 7 if race else 5
    top = 0.86 if race else 0.74
    for i in range(count):
        x = -w * 0.8 + (2 * w * 0.8) * i / (count - 1)
        fin = [[(x - 0.02, y0 - 0.25, z0 + 0.05), (x - 0.02, y1 + 0.02, z0 + 0.05), (x - 0.02, y1 + 0.02, top), (x - 0.02, y0 - 0.1, z0 + 0.25)],
               [(x + 0.02, y0 - 0.25, z0 + 0.05), (x + 0.02, y1 + 0.02, z0 + 0.05), (x + 0.02, y1 + 0.02, top), (x + 0.02, y0 - 0.1, z0 + 0.25)]]
        solid(m, fin, "Trim")
    if race:
        for side in (-1, 1):
            rounded_box(m, (side * w, (y0 + y1) / 2, z0 + 0.25), (0.04, y0 - y1, 0.5), "Trim", 0.015)


# --- SPOILER ---------------------------------------------------------------------------

def ducktail(m):
    def section(x):
        x = min(abs(x), 3.0)
        a, b = deck(-7.25, x), deck(-8.3, x)
        return [(-7.25, a - 0.02), (-7.25, a + 0.01), (-8.4, b + 0.38), (-8.5, b + 0.3), (-8.44, b - 0.04)]
    solid(m, across(span(-3.12, 3.12, 12), section), "Paint")


def airfoil(m, y_front, chord, height, half_span, color="Trim", thick=0.08, lift=0.06):
    def section(x):
        yb = y_front - chord
        return [(y_front, height), (y_front - 0.08, height + thick * 0.7), (yb + 0.06, height + lift + thick * 0.4),
                (yb, height + lift), (yb + 0.06, height + lift - thick * 0.3), (y_front - 0.1, height - thick * 0.3)]
    solid(m, across(span(-half_span, half_span, 8), section), color)


def low_wing(m):
    base = deck(-8.0)
    h = base + 0.45
    airfoil(m, -7.62, 0.72, h, 2.95, thick=0.07, lift=0.05)
    for side in (-1, 1):
        rounded_box(m, (side * 1.9, -8.0, (base + h) / 2), (0.06, 0.26, h - base + 0.05), "Trim", 0.02)


def gt_wing(m):
    base = deck(-8.1)
    h = base + 1.05
    airfoil(m, -7.72, 1.05, h, 3.25, thick=0.09, lift=0.12)
    for side in (-1, 1):
        rounded_box(m, (side * 3.28, -8.25, h + 0.08), (0.05, 1.15, 0.58), "Trim", 0.02)
        rounded_box(m, (side * 1.55, -8.02, (base + h) / 2), (0.07, 0.34, h - base + 0.05), "Trim", 0.025,
                    Matrix.Rotation(math.radians(-12), 3, "X"))


def swan_neck(m):
    base = deck(-7.6)
    h = deck(-8.3) + 0.95
    airfoil(m, -7.95, 0.9, h, 3.15, thick=0.09, lift=0.1)
    for side in (-1, 1):
        rounded_box(m, (side * 3.18, -8.4, h + 0.06), (0.05, 1.0, 0.5), "Trim", 0.02)
        path = [(-7.55, base - 0.02), (-7.62, base + 0.5), (-7.85, h + 0.12), (-8.15, h + 0.22), (-8.32, h + 0.1)]
        rows = []
        for i, (y, z) in enumerate(path):
            j, k = min(i + 1, len(path) - 1), max(i - 1, 0)
            dy, dz = path[j][0] - path[k][0], path[j][1] - path[k][1]
            length = math.hypot(dy, dz) or 1
            py, pz = -dz / length * 0.09, dy / length * 0.09
            x = side * 1.45
            rows.append([(x - 0.03, y + py, z + pz), (x + 0.03, y + py, z + pz), (x + 0.03, y - py, z - pz), (x - 0.03, y - py, z - pz)])
        solid(m, rows, "Trim")


# --- BODY PARTS ------------------------------------------------------------------------

def widebody(m):
    """Bolt-on flares round all four arches, with rivets, out to cover poked wheels."""
    for axle in (FRONT_AXLE, REAR_AXLE):
        for side in (-1, 1):
            rows, rivets = [], []
            angles = span(math.radians(4), math.radians(176), 18)
            for k, a in enumerate(angles):
                def at(r):
                    return axle + r * math.cos(a), WHEEL_RADIUS + 0.05 + r * math.sin(a)
                yo, zo = at(ARCH + 0.38)
                yi, zi = at(ARCH + 0.02)
                ym, zm = at(ARCH + 0.12)
                xb_out = body_x(yo, zo) - 0.03
                xb_in = body_x(yi, zi) - 0.06
                loop = [(xb_out, yo, zo), (3.72, ym, zm), (3.8, yi, zi), (3.76, *at(ARCH - 0.02)), (xb_in, *at(ARCH - 0.02))]
                rows.append([(side * x, y, z) for x, y, z in loop])
                if k % 3 == 1:
                    ry, rz = at(ARCH + 0.22)
                    rivets.append((side * (3.68 + 0.02), ry, rz))
            solid(m, rows, "Paint")
            for p in rivets:
                disc(m, p, (side, 0, 0), 0.04, 0.03, "Chrome", 8)


def vented_hood(m):
    for side in (-1, 1):
        x, y = side * 0.95, 6.1
        z = deck(y, abs(x)) + 0.01
        rounded_box(m, (x, y, z), (1.0, 1.0, 0.05), "Trim", 0.02)
        for k in range(5):
            rounded_box(m, (x, y - 0.4 + k * 0.2, z + 0.03), (0.92, 0.05, 0.05), "Paint", 0.015)


def carbon_hood(m):
    xs = span(-2.98, 2.98, 14)
    ys = span(8.3, 3.7, 14)
    rows = [[(x, y, deck(y, x) + 0.012) for x in xs] for y in ys]
    m.grid(rows, lambda i, j: "Carbon")


def roof_scoop(m):
    def section(x):
        return [(0.32, top_z(0.32) + 0.04), (0.24, top_z(0.24) + 0.3), (-0.8, top_z(-0.8) + 0.12), (-0.92, top_z(-0.92) + 0.04)]
    solid(m, across(span(-0.62, 0.62, 4), section), "Paint")
    rounded_box(m, (0, 0.3, top_z(0.3) + 0.17), (1.0, 0.04, 0.18), "Trim", 0.02)


def quad_tips(m):
    for x in (1.6, 2.02):  # (the stock tips are on the left; these make four)
        disc(m, (x, -8.62, 0.66), (0, -1, 0), 0.14, 0.42, "Chrome", 12)
        disc(m, (x, -9.03, 0.66), (0, -1, 0), 0.1, 0.02, "Well", 12)


def mud_flaps(m):
    for axle in (FRONT_AXLE, REAR_AXLE):
        for side in (-1, 1):
            rounded_box(m, (side * 2.92, axle - ARCH - 0.06, 0.6), (0.95, 0.05, 0.84), "Trim", 0.03)


def tow_hook(m):
    rounded_box(m, (2.25, 8.74, 0.98), (0.2, 0.08, 0.4), "Tow", 0.03, Matrix.Rotation(math.radians(8), 3, "Y"))


# Every kit mod's options and how each is made (the stock option has no pieces).
KITS = {
    "KitFront": {"Lip": front_lip, "Splitter": splitter, "Canards": canards},
    "KitSides": {"Skirts": skirts, "Aero": lambda m: skirts(m, aero=True)},
    "KitRear": {"Diffuser": diffuser, "Race": lambda m: diffuser(m, race=True)},
    "Spoiler": {"Ducktail": ducktail, "LowWing": low_wing, "GTWing": gt_wing, "SwanNeck": swan_neck},
    "Fenders": {"Widebody": widebody},
    "Hood": {"Vented": vented_hood, "Carbon": carbon_hood},
    "Roof": {"Scoop": roof_scoop},
    "Exhaust": {"Quad": quad_tips},
    "MudFlaps": {"On": mud_flaps},
    "TowHook": {"On": tow_hook},
}


def build_kit():
    """The coupe (for previews) and every kit part, each its own objects."""
    if not bpy.data.objects.get("Coupe_Paint"):
        coupe["build"]()
    scene = bpy.data.scenes[coupe["SCENE"]]
    col = bpy.data.collections.get(COLLECTION) or bpy.data.collections.new(COLLECTION)
    if col.name not in scene.collection.children:
        scene.collection.children.link(col)
    for o in list(col.objects):
        me = o.data
        bpy.data.objects.remove(o)
        if me and me.users == 0:
            bpy.data.meshes.remove(me)
    parts = {}
    for mod, options in KITS.items():
        for value, make in options.items():
            m = Mesh()
            make(m)
            obj = m.make("KitTmp", col, 30)
            pieces = coupe["split_by_color"]([obj], col, prefix=f"Kit_{mod}_{value}_")
            parts[(mod, value)] = pieces
    build_kit.parts = parts
    for (mod, value), pieces in parts.items():
        print(mod, value, [(p.name, len(p.data.polygons)) for p in pieces])
    return parts


def show(selection):
    """Shows only the chosen option of each kit mod (for renders): {mod: value}."""
    for (mod, value), pieces in build_kit.parts.items():
        on = selection.get(mod) == value
        for p in pieces:
            p.hide_render = not on
            p.hide_viewport = not on


COMBOS = {
    "street": {"KitFront": "Lip", "KitSides": "Skirts", "Spoiler": "Ducktail", "Exhaust": "Quad"},
    "track": {"KitFront": "Canards", "KitSides": "Aero", "KitRear": "Race", "Spoiler": "GTWing", "Hood": "Vented", "Roof": "Scoop"},
    "drift": {"KitFront": "Splitter", "KitSides": "Aero", "KitRear": "Diffuser", "Spoiler": "SwanNeck", "Fenders": "Widebody", "Hood": "Carbon", "TowHook": "On", "MudFlaps": "On"},
}


def render_combos():
    paths = []
    for name, selection in COMBOS.items():
        show(selection)
        paths += coupe["render_previews"](prefix=f"kit_{name}")
    show({})
    return paths


def export_kit(name="CoupeKit"):
    show({mod: None for mod in KITS})
    objects = [p for pieces in build_kit.parts.values() for p in pieces]
    for p in objects:
        p.hide_viewport = False
    os.makedirs(coupe["OUT"], exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    path = os.path.join(coupe["OUT"], name + ".fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, global_scale=0.01, apply_unit_scale=True,
                             axis_forward="-Z", axis_up="Y", mesh_smooth_type="FACE", use_triangles=True,
                             bake_space_transform=True, path_mode="STRIP", add_leaf_bones=False)
    print("wrote", path, os.path.getsize(path))
    return path


EXTRA = {"Chrome": ', Reflectance = 0.25', "Carbon": ', Reflectance = 0.15'}


def write_manifest():
    """src/shared/CarKits/Coupe.lua: each option's pieces, in Roblox car space."""
    lines = ["-- The coupe's body kit pieces (written by CarArt/build_coupe_kit.py: don't edit by hand).",
             "-- Kit mod -> option -> pieces (like the car manifest's Body), in car space.", "return {"]
    for mod, options in KITS.items():
        lines.append(f"\t{mod} = {{")
        for value in options:
            lines.append(f"\t\t{value} = {{")
            for p in build_kit.parts[(mod, value)]:
                c = sum((p.matrix_world @ Vector(b) for b in p.bound_box), Vector()) / 8
                d = p.dimensions
                color = p.name.rsplit("_", 1)[1]
                lines.append(f'\t\t\t{{ Name = "{p.name}", Color = "{color}", Center = {{ {c.x:.3f}, {c.z:.3f}, {-c.y:.3f} }}, '
                             f'Size = {{ {max(d.x, 0.01):.3f}, {max(d.z, 0.01):.3f}, {max(d.y, 0.01):.3f} }}{EXTRA.get(color, "")} }},')
            lines.append("\t\t},")
        lines.append("\t},")
    lines.append("}")
    path = os.path.join(HERE, "..", "src", "shared", "CarKits", "Coupe.lua")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", os.path.normpath(path))
    return path
