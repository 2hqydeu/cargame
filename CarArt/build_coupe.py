# The coupe, take two (the user: the first pass "looks legit identical to the already
# existing car... loose the simple plain boring ness"). A 90s German sports coupe after
# the user's E36 references, modelled as real curved surfaces with smooth shading:
#   * the lower body is lofted through key cross-sections (rocker, waist, a crease along
#     the side, shoulder, deck), resampled densely and eased, with the wheel arches
#     flaring out of the waist and cut round the wheels;
#   * the glasshouse is its own loft with tumblehome; the windshield and rear window are
#     its glass faces, the side windows are glass panels laid on it with exact outlines
#     (the rear side window's back corner hooks forward at the bottom);
#   * the front leans back into a dark headlight band with four round lamps and a twin
#     grille, over a bumper with an intake, fog lights and a black lip; the rear has wide
#     taillights wrapping the corners, a lip on the trunk, a black diffuser and twin tips.
# Our own car: no badges or logos, and the grille is our own shape.
#
# Same frame as the starter car (front axle y = 5.4, rear y = -5.1, wheels 2.92 out,
# radius 1.15), so the physics and the wheel meshes (and rim styles) are shared.
# 1 Blender unit = 1 stud; the car faces +Y (Roblox -Z), +X is its right, ground z = 0.
#
# Live Blender (MCP):  g = {"__file__": path, "__name__": "coupe"}; exec(open(path).read(), g)
#                      g["build"](); g["render_previews"](); g["export_body"]()
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")
SCENE = "Coupe"

# (materials and the wheel come from the first car's script, so both share one wheel)
_base_path = os.path.join(HERE, "build_starter_car.py")
base = {"__file__": _base_path, "__name__": "starter_car_lib"}
exec(open(_base_path).read(), base)
material, wheel = base["material"], base["wheel"]
COLORS = base["COLORS"]
COLORS.update({"Indicator": (255, 160, 40), "Fog": (255, 214, 90), "Chrome": (196, 200, 208)})
WHEEL_RADIUS, WHEEL_X = base["WHEEL_RADIUS"], base["WHEEL_X"]
FRONT_AXLE, REAR_AXLE = base["FRONT_AXLE"], base["REAR_AXLE"]


# --- a mesh builder with smooth shading ------------------------------------------------

class Mesh:
    def __init__(self):
        self.verts, self.faces = [], []

    def v(self, p):
        self.verts.append(Vector(p))
        return len(self.verts) - 1

    def face(self, idx, color):
        self.faces.append((list(idx), color))

    def grid(self, rows, color_of, close=False):
        """rows: lists of points of equal length (one per station). Faces between
        neighbouring rows; color_of(i, j) picks each face's color."""
        ids = [[self.v(p) for p in row] for row in rows]
        n = len(rows[0])
        last = n if close else n - 1
        for i in range(len(rows) - 1):
            for j in range(last):
                k = (j + 1) % n
                self.face([ids[i][j], ids[i][k], ids[i + 1][k], ids[i + 1][j]], color_of(i, j))
        return ids

    def make(self, name, collection, smooth_angle=34):
        me = bpy.data.meshes.new(name)
        bm = bmesh.new()
        bv = [bm.verts.new(p) for p in self.verts]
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
        obj = bpy.data.objects.new(name, me)
        collection.objects.link(obj)
        smooth(obj, smooth_angle)
        return obj


def smooth(obj, angle):
    for p in obj.data.polygons:
        p.use_smooth = angle is not None
    if angle is None:
        return
    try:
        obj.data.set_sharp_from_angle(angle=math.radians(angle))
    except Exception:
        try:
            obj.data.use_auto_smooth = True
            obj.data.auto_smooth_angle = math.radians(angle)
        except Exception:
            pass


def ease(a, b, t):
    t = max(0.0, min(1.0, t))
    t = t * t * (3 - 2 * t)
    return a + (b - a) * t


def keyed(keys, y):
    """A value along the car from keyframes [(y, value), ...] (front to back), eased."""
    if y >= keys[0][0]:
        return keys[0][1]
    for (ya, a), (yb, b) in zip(keys, keys[1:]):
        if yb <= y <= ya:
            return ease(a, b, (ya - y) / (ya - yb))
    return keys[-1][1]


# --- the lower body --------------------------------------------------------------------
# Key cross-sections, front to back: y, bottom, waist z, crease z, shoulder z, deck z,
# rocker half-width, waist half-width (the flares swell it at the axles), crease and
# shoulder half-widths.
KEYS = [
    (8.98, 0.84, 1.00, 1.20, 1.30, 1.32, 2.60, 2.86, 2.90, 2.84),  # bumper nose
    (8.88, 0.60, 1.00, 1.45, 1.55, 1.58, 2.94, 3.10, 3.14, 3.08),  # bumper face
    (8.70, 0.56, 1.06, 2.04, 2.12, 2.16, 3.10, 3.26, 3.30, 3.25),  # top of the headlight band
    (8.40, 0.56, 1.16, 2.24, 2.34, 2.40, 3.18, 3.38, 3.42, 3.36),
    (7.50, 0.58, 1.30, 2.38, 2.52, 2.62, 3.22, 3.48, 3.50, 3.40),
    (5.40, 0.62, 1.42, 2.48, 2.70, 2.86, 3.24, 3.56, 3.54, 3.40),  # front axle: a slight flare
    (3.60, 0.62, 1.50, 2.55, 2.86, 2.98, 3.22, 3.44, 3.50, 3.38),
    (0.00, 0.62, 1.50, 2.60, 2.98, 3.06, 3.20, 3.42, 3.50, 3.38),
    (-3.20, 0.62, 1.52, 2.65, 3.05, 3.12, 3.22, 3.45, 3.51, 3.40),
    (-5.10, 0.64, 1.55, 2.70, 3.10, 3.18, 3.24, 3.58, 3.55, 3.42),  # rear axle: a slight flare
    (-7.20, 0.66, 1.60, 2.74, 3.14, 3.22, 3.22, 3.48, 3.50, 3.38),
    (-8.40, 0.70, 1.62, 2.75, 3.13, 3.22, 3.14, 3.36, 3.40, 3.28),
    (-8.85, 0.74, 1.60, 2.70, 3.00, 3.10, 2.98, 3.18, 3.22, 3.10),
    (-9.02, 0.86, 1.50, 2.55, 2.76, 2.80, 2.76, 2.94, 2.98, 2.88),  # tail face
]
FIELDS = ["zb", "zw", "zc", "zs", "zd", "wl", "ww", "wc", "ws"]


def body_at(y):
    """The lower body's numbers at y (eased between the key sections)."""
    return {name: keyed([(k[0], k[1 + f]) for k in KEYS], y) for f, name in enumerate(FIELDS)}


def body_stations():
    ys = []
    for a, b in zip(KEYS, KEYS[1:]):
        n = max(1, int(math.ceil((a[0] - b[0]) / 0.55)))
        ys += [a[0] - (a[0] - b[0]) * i / n for i in range(n)]
    ys.append(KEYS[-1][0])
    return ys


def body_section(y):
    """One cross-section, round from the middle of the floor: under-floor edge, rocker,
    the swelling waist, the crease, the shoulder, the deck curving up to the middle."""
    s = body_at(y)
    half = [
        (s["wl"] - 0.35, s["zb"]),
        (s["wl"], s["zb"] + 0.2),
        (s["ww"] - 0.04, (s["zb"] + s["zw"]) / 2 + 0.05),
        (s["ww"], s["zw"]),
        ((s["ww"] + s["wc"]) / 2 + 0.03, (s["zw"] + s["zc"]) / 2),
        (s["wc"], s["zc"]),
        (s["ws"], s["zs"]),
        (s["ws"] - 0.45, s["zd"] - 0.05),
        (s["ws"] * 0.6, s["zd"]),
        (s["ws"] * 0.25, s["zd"] + 0.04),
    ]
    right = [(x, y, z) for x, z in half]
    left = [(-x, y, z) for x, z in reversed(half)]
    return [(0, y, s["zb"])] + right + [(0, y, s["zd"] + 0.05)] + left


def lower_body(m):
    rows = [body_section(y) for y in body_stations()]
    ids = m.grid(rows, lambda i, j: "Paint", close=True)
    for row, flip in ((ids[0], False), (ids[-1], True)):  # caps, fanned from the middle
        n = len(row)
        center = m.v(sum((m.verts[i] for i in row), Vector()) / n)
        for j in range(n):
            a, b = row[j], row[(j + 1) % n]
            m.face([a, b, center] if not flip else [b, a, center], "Paint")


# --- the glasshouse --------------------------------------------------------------------
WS_FOOT, ROOF_FRONT, ROOF_BACK, REAR_FOOT = 4.0, 1.1, -2.35, -5.35
ROOF = 5.02
TOP_HALF = 2.36


def belt_z(y):
    return body_at(y)["zs"] - 0.02


def belt_half(y):
    return keyed([(WS_FOOT, 3.1), (2.8, 3.22), (-3.0, 3.24), (REAR_FOOT, 3.16)], y)


def top_z(y):
    if y >= ROOF_FRONT:  # the windshield, bowed a little
        t = (WS_FOOT - y) / (WS_FOOT - ROOF_FRONT)
        z0 = belt_z(WS_FOOT) + 0.03
        return z0 + (ROOF - z0) * (1 - (1 - t) ** 1.35)
    if y <= ROOF_BACK:  # the rear window
        t = (y - REAR_FOOT) / (ROOF_BACK - REAR_FOOT)
        z0 = belt_z(REAR_FOOT) + 0.03
        return z0 + (ROOF - z0) * (1 - (1 - t) ** 1.5)
    t = (y - ROOF_BACK) / (ROOF_FRONT - ROOF_BACK)
    return ROOF + 0.05 * math.sin(math.pi * t)  # (a slight crown front to back)


def top_half(y):
    """How far out the roof edge (the top of the side) is: at the windshield and rear
    window it runs out to the belt line at their feet (the A- and C-pillars)."""
    if y >= ROOF_FRONT:
        t = (WS_FOOT - y) / (WS_FOOT - ROOF_FRONT)
        return belt_half(y) + (TOP_HALF - belt_half(y)) * t ** 0.8
    if y <= ROOF_BACK:
        t = (y - REAR_FOOT) / (ROOF_BACK - REAR_FOOT)
        return belt_half(y) + (TOP_HALF - belt_half(y)) * t ** 0.8
    return TOP_HALF


def side_point(side, y, t, out=0.0):
    """A point on the glasshouse's side: t = 0 at the belt line, 1 at the roof edge
    (the side bows out a little in between); out lifts it off the surface."""
    zb, zt = belt_z(y), top_z(y)
    wb, wt = belt_half(y), top_half(y)
    x = wb + (wt - wb) * t + 0.07 * math.sin(math.pi * t)
    z = zb + (zt - zb) * t
    dx, dz = (wt - wb) + 0.07 * math.pi * math.cos(math.pi * t), (zt - zb)
    length = math.hypot(dx, dz) or 1
    nx, nz = dz / length, -dx / length
    return (side * (x + nx * out), y, z + nz * out)


SIDE_T = [0.0, 0.3, 0.6, 0.86, 1.0]  # rows up the side (to the roof edge)


def glasshouse_section(y):
    zt = top_z(y)
    wt = top_half(y)
    right = [side_point(1, y, t) for t in SIDE_T] + [(wt * 0.62, y, zt + 0.03), (wt * 0.28, y, zt + 0.05)]
    right = [(belt_half(y) - 0.05, y, belt_z(y) - 0.3)] + right  # (a skirt down into the body)
    # one loop from the left skirt up over the roof and down to the right skirt
    left = [(-x, yy, z) for x, yy, z in right]
    return left + [(0, y, zt + 0.06)] + list(reversed(right))


def glasshouse_stations():
    ys = []
    for a, b, step in ((WS_FOOT, ROOF_FRONT, 0.3), (ROOF_FRONT, ROOF_BACK, 0.6), (ROOF_BACK, REAR_FOOT, 0.3)):
        n = max(1, int(math.ceil((a - b) / step)))
        ys += [a - (a - b) * i / n for i in range(n)]
    ys.append(REAR_FOOT)
    return ys


def glasshouse(m):
    ys = glasshouse_stations()
    rows = [glasshouse_section(y) for y in ys]
    n = len(rows[0])
    side_cols = len(SIDE_T)  # (skirt + side rows on each side; the rest is the top)

    def color(i, j):
        y = (ys[i] + ys[i + 1]) / 2
        on_top = side_cols <= j < n - 1 - side_cols
        if on_top and (y > ROOF_FRONT + 0.01 or y < ROOF_BACK - 0.01):
            return "Glass"
        return "Paint"

    ids = m.grid(rows, color)
    for row, flip in ((ids[0], False), (ids[-1], True)):
        center = m.v(sum((m.verts[i] for i in row), Vector()) / len(row))
        for j in range(len(row) - 1):
            a, b = row[j], row[j + 1]
            m.face([a, b, center] if not flip else [b, a, center], "Paint")


def side_windows(m):
    """Glass laid on the glasshouse's sides: the door glass (its front follows the
    A-pillar down to the mirror), a thin dark divider, and the rear side window, whose
    back edge rakes down and hooks forward at the bottom."""
    lift = 0.025

    def panel(side, y0, y1, t_lo, t_hi, color, steps=10, rows=4):
        grid = []
        for i in range(steps + 1):
            y = y0 + (y1 - y0) * i / steps
            lo, hi = t_lo(y), t_hi(y)
            grid.append([side_point(side, y, lo + (hi - lo) * k / rows, lift) for k in range(rows + 1)])
        m.grid(grid, lambda i, j: color)

    def quarter_hi(y):  # the back edge: rakes down from the top
        return 0.86 if y > -2.25 else max(0.25, 0.86 - (-2.25 - y) / 1.1 * 0.61)

    def quarter_lo(y):  # ...and hooks forward at the bottom
        return 0.05 if y > -3.05 else min(0.25, 0.05 + (-3.05 - y) / 0.3 * 0.2)

    for side in (-1, 1):
        panel(side, 3.82, -0.72, lambda y: 0.05, lambda y: 0.86, "Glass", steps=14)
        panel(side, -0.72, -0.98, lambda y: 0.05, lambda y: 0.86, "Trim", steps=1)
        panel(side, -0.98, -3.35, quarter_lo, quarter_hi, "Glass", steps=12)


# --- the details -----------------------------------------------------------------------

def rounded_box(m, center, size, color, radius=0.06, turn=None):
    """A box with chamfered edges (the hull of its corners pulled in by radius)."""
    hx, hy, hz = (s / 2 for s in size)
    r = min(radius, hx * 0.9, hy * 0.9, hz * 0.9)
    pts = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                for ox, oy, oz in ((r, 0, 0), (0, r, 0), (0, 0, r)):
                    pts.append(Vector((sx * (hx - r + ox), sy * (hy - r + oy), sz * (hz - r + oz))))
    if turn is not None:
        pts = [turn @ p for p in pts]
    pts = [p + Vector(center) for p in pts]
    bm = bmesh.new()
    for p in pts:
        bm.verts.new(p)
    bmesh.ops.convex_hull(bm, input=bm.verts)
    lookup = {v: m.v(v.co) for v in bm.verts}
    for f in bm.faces:
        m.face([lookup[v] for v in f.verts], color)
    bm.free()


def lamp(m, center, normal, radius, depth, color, segments=14):
    """A round lamp (a short cylinder) facing along normal."""
    n = Vector(normal).normalized()
    u = n.cross(Vector((0, 0, 1)))
    if u.length < 0.01:
        u = Vector((1, 0, 0))
    u.normalize()
    w = n.cross(u).normalized()
    c = Vector(center)
    back = [c + (u * math.cos(2 * math.pi * k / segments) + w * math.sin(2 * math.pi * k / segments)) * radius for k in range(segments)]
    ib = [m.v(p) for p in back]
    ifr = [m.v(p + n * depth) for p in back]
    for k in range(segments):
        m.face([ib[k], ib[(k + 1) % segments], ifr[(k + 1) % segments], ifr[k]], color)
    m.face(list(reversed(ib)), color)
    m.face(ifr, color)


def front_end(m):
    # the band leans back between the bumper's top and the nose
    a, b = KEYS[1], KEYS[2]
    foot, top = Vector((0, a[0], a[4])), Vector((0, b[0], b[4]))
    along = (top - foot).length
    up = (top - foot).normalized()
    normal = Vector((0, up.z, -up.y))  # forward and a little up
    lean = Matrix((Vector((1, 0, 0)), up, normal)).transposed()

    def on_band(x, s, out=0.02):
        return foot + Vector((x, 0, 0)) + up * s + normal * out

    rounded_box(m, on_band(0, along * 0.5, 0.0), (6.3, along * 0.95, 0.12), "Trim", 0.03, lean)
    for side in (-1, 1):
        for cx, r in ((2.55, 0.25), (1.82, 0.23)):
            c = on_band(side * cx, along * 0.5, 0.04)
            lamp(m, c, normal, r + 0.05, 0.05, "Chrome")
            lamp(m, c + normal * 0.02, normal, r, 0.06, "Headlight")
        rounded_box(m, on_band(side * 0.5, along * 0.5, 0.06), (0.66, along * 0.82, 0.08), "Chrome", 0.06, lean)
        rounded_box(m, on_band(side * 0.5, along * 0.5, 0.1), (0.5, along * 0.66, 0.05), "Trim", 0.04, lean)
    # the bumper: an intake, fog lights, amber corners, a rubbing strip, a black lip
    rounded_box(m, (0, 8.99, 0.98), (2.5, 0.1, 0.3), "Trim", 0.05)
    for side in (-1, 1):
        rounded_box(m, (side * 2.2, 8.97, 0.98), (0.62, 0.1, 0.24), "Trim", 0.04)
        rounded_box(m, (side * 2.2, 9.0, 0.98), (0.5, 0.08, 0.16), "Fog", 0.04)
        rounded_box(m, (side * 2.82, 8.76, 1.34), (0.42, 0.14, 0.13), "Indicator", 0.03, Matrix.Rotation(math.radians(-25 * side), 3, "Z"))
    rounded_box(m, (0, 8.97, 1.36), (5.0, 0.08, 0.09), "Trim", 0.03)
    rounded_box(m, (0, 8.62, 0.58), (6.0, 0.8, 0.14), "Trim", 0.05)


def sides(m):
    for side in (-1, 1):
        rounded_box(m, (side * 3.2, -0.1, 0.72), (0.22, 7.0, 0.28), "Trim", 0.06)  # side skirt
        rounded_box(m, (side * 3.475, 0.4, 1.56), (0.07, 6.2, 0.1), "Trim", 0.03)  # rubbing strip
        rounded_box(m, (side * 3.5, -0.45, 2.64), (0.08, 0.5, 0.1), "Trim", 0.03)  # door handle
        y0 = 3.45  # mirror: a stalk from the door and a rounded head
        rounded_box(m, (side * 3.3, y0, 3.08), (0.32, 0.24, 0.14), "Paint", 0.05)
        twist = Matrix.Rotation(math.radians(8 * side), 3, "Z")
        rounded_box(m, (side * 3.66, y0 - 0.02, 3.28), (0.62, 0.32, 0.4), "Paint", 0.12, twist)
        rounded_box(m, (side * 3.68, y0 - 0.19, 3.28), (0.5, 0.04, 0.3), "Trim", 0.04, twist)


def rear_end(m):
    y = KEYS[-1][0]
    for side in (-1, 1):
        rounded_box(m, (side * 1.8, y - 0.03, 2.38), (2.2, 0.1, 0.46), "Taillight", 0.04)
        rounded_box(m, (side * 1.8, y - 0.05, 2.22), (2.1, 0.08, 0.1), "Indicator", 0.03)
        rounded_box(m, (side * 2.94, -8.82, 2.4), (0.14, 0.5, 0.44), "Taillight", 0.04, Matrix.Rotation(math.radians(30 * side), 3, "Z"))
    rounded_box(m, (0, y - 0.03, 2.38), (1.4, 0.08, 0.4), "Trim", 0.04)     # between the lights
    rounded_box(m, (0, y - 0.04, 1.3), (2.0, 0.1, 0.46), "Trim", 0.04)      # plate
    rounded_box(m, (0, -8.8, 0.74), (5.6, 0.6, 0.18), "Trim", 0.05)        # diffuser
    rounded_box(m, (0, -8.55, 3.27), (6.3, 0.5, 0.1), "Paint", 0.05)        # a lip on the trunk
    rounded_box(m, (0, y - 0.04, 1.75), (5.6, 0.08, 0.09), "Trim", 0.03)   # bumper strip
    for x in (-2.15, -1.62):  # twin tips on the left
        lamp(m, (x, -8.75, 0.78), (0, -1, 0), 0.15, 0.42, "Chrome", 12)


# --- wheel arches ----------------------------------------------------------------------

def cut_wheel_arches(obj, collection, radius=WHEEL_RADIUS + 0.27):
    cutters = []
    for y in (FRONT_AXLE, REAR_AXLE):
        for side in (-1, 1):
            m = Mesh()
            seg = 24
            ring = [(y + radius * math.cos(2 * math.pi * k / seg), WHEEL_RADIUS + 0.05 + radius * math.sin(2 * math.pi * k / seg)) for k in range(seg)]
            ia = [m.v((side * 1.9, yy, zz)) for yy, zz in ring]
            ib = [m.v((side * 4.4, yy, zz)) for yy, zz in ring]
            for k in range(seg):
                m.face([ia[k], ia[(k + 1) % seg], ib[(k + 1) % seg], ib[k]], "Well")
            m.face(ia, "Well")
            m.face(list(reversed(ib)), "Well")
            cutters.append(m.make("Cutter", collection, None))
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
    smooth(obj, 34)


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
    m.face([m.v((-60, -60, 0)), m.v((60, -60, 0)), m.v((60, 60, 0)), m.v((-60, 60, 0))], "Trim")
    m.make("CoupeGround", collection, None)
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


def split_by_color(objs, collection, prefix="Coupe_"):
    """Everything joined, then one object per material: Coupe_Paint, Coupe_Glass..."""
    bm = bmesh.new()
    mats = []
    for o in objs:
        names = [mt.name for mt in o.data.materials]
        for name in names:
            if name not in mats:
                mats.append(name)
        tmp = bmesh.new()
        tmp.from_mesh(o.data)
        remap = [mats.index(n) for n in names]
        for f in tmp.faces:
            f.material_index = remap[f.material_index] if f.material_index < len(remap) else 0
        me = bpy.data.meshes.new("tmp")
        tmp.to_mesh(me)
        tmp.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    out = []
    for i, name in enumerate(mats):
        part = bm.copy()
        bmesh.ops.delete(part, geom=[f for f in part.faces if f.material_index != i], context="FACES")
        if not part.faces:
            part.free()
            continue
        for f in part.faces:
            f.material_index = 0
        old = bpy.data.objects.get(prefix + name)
        if old:  # (a leftover from an earlier build, in another scene)
            old.name = old.name + "_old"
        me = bpy.data.meshes.new(prefix + name)
        part.to_mesh(me)
        part.free()
        me.materials.append(material(name))
        o = bpy.data.objects.new(prefix + name, me)
        collection.objects.link(o)
        smooth(o, 34 if name in ("Paint", "Glass", "Well") else 30)
        out.append(o)
    bm.free()
    for o in objs:
        me = o.data
        bpy.data.objects.remove(o)
        bpy.data.meshes.remove(me)
    return out


def build():
    scene = fresh_scene()
    car = bpy.data.collections["CoupeCar"]
    prev = bpy.data.collections["CoupePreview"]
    m = Mesh()
    lower_body(m)
    body = m.make("CoupeLower", car)
    cut_wheel_arches(body, car)
    g = Mesh()
    glasshouse(g)
    side_windows(g)
    house = g.make("CoupeHouse", car)
    d = Mesh()
    front_end(d)
    sides(d)
    rear_end(d)
    det = d.make("CoupeDetails", car, 30)
    parts = split_by_color([body, house, det], car)
    for (y, side, name) in ((FRONT_AXLE, 1, "CoupeFR_"), (FRONT_AXLE, -1, "CoupeFL_"), (REAR_AXLE, 1, "CoupeRR_"), (REAR_AXLE, -1, "CoupeRL_")):
        tire, rim, back = wheel((side * WHEEL_X, y, WHEEL_RADIUS), side)
        tire.make(name + "Tire", prev)
        rim.make(name + "Rim", prev)
        back.make(name + "RimBack", prev)
    preview_stage(scene, prev)
    build.parts = parts
    for o in parts:
        c = sum((o.matrix_world @ Vector(b) for b in o.bound_box), Vector()) / 8
        dm = o.dimensions
        # (in Roblox car space: Blender (x, y, z) is (x, z, -y))
        print(o.name, len(o.data.polygons), "faces | center", (round(c.x, 3), round(c.z, 3), round(-c.y, 3)),
              "size", (round(dm.x, 3), round(dm.z, 3), round(dm.y, 3)))
    return parts


def export_body(objects=None, name="Coupe"):
    objects = objects or build.parts
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    path = os.path.join(OUT, name + ".fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, global_scale=0.01, apply_unit_scale=True,
                             axis_forward="-Z", axis_up="Y", mesh_smooth_type="FACE", use_triangles=True,
                             bake_space_transform=True, path_mode="STRIP", add_leaf_bones=False)
    print("wrote", path, os.path.getsize(path))
    return path


def render_previews(prefix="coupe_v2", paint=(30, 84, 48)):
    """Front three-quarter, side and rear three-quarter shots into CarArt/."""
    scene = bpy.data.scenes[SCENE]
    lin = base["lin"]
    mat = bpy.data.materials.get("Paint")
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*[lin(c) for c in paint], 1)
    bsdf.inputs["Roughness"].default_value = 0.3
    cam_data = bpy.data.cameras.get("CoupeCam") or bpy.data.cameras.new("CoupeCam")
    cam_data.lens = 45
    cam = bpy.data.objects.get("CoupeCam") or bpy.data.objects.new("CoupeCam", cam_data)
    if cam.name not in scene.collection.objects:
        scene.collection.objects.link(cam)
    scene.camera = cam
    try:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    target = Vector((0, 0, 2.1))
    paths = []
    for name, eye in (("front", Vector((15, 21, 6.0))), ("side", Vector((26, 0.5, 3.0))), ("rear", Vector((-16, -20, 6.5)))):
        cam.location = eye
        cam.rotation_euler = (target - eye).to_track_quat("-Z", "Y").to_euler()
        path = os.path.join(HERE, f"{prefix}_{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True, scene=scene.name)
        paths.append(path)
    return paths
