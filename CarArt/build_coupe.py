# The starter car: a 90s German sports coupe after the user's E36 references, in clean
# low-poly. Take four. The user on take three: it "looks INSANLY cartoonish and squarish"
# (they like low-poly, not toy proportions). So this one starts from the real car's
# numbers, scaled to our wheels (1 m = 3.89 studs: the wheelbase is 10.5 studs):
#   * a high belt line and a shallow glasshouse with thin pillars (a toy has a tall
#     bubble cabin on a short body);
#   * a flat hood ending in a near-vertical nose, a short high trunk, the body tucked in
#     at the sills, crisp creases instead of puffy curves;
#   * the small things that make a real car: door, hood and trunk shut lines, a fuel
#     flap, window seals and a black cowl, headlights with chrome reflectors under one
#     dark housing a side, bumper rubbing strips, round fog lights in the side intakes,
#     two-tone taillights wrapping the corners, an M-style lip on the trunk.
# Our own car: no badges or logos, and the grille is our own shape.
#
# Same frame as before (front axle y = 5.4, rear y = -5.1, wheels 2.92 out, radius
# 1.15), so the physics, the wheel meshes and the rim styles are shared.
# 1 Blender unit = 1 stud; the car faces +Y (Roblox -Z), +X is its right, ground z = 0.
#
# Live Blender (MCP):  g = {"__file__": path, "__name__": "coupe"}; exec(open(path).read(), g)
#                      g["build"](); g["render_previews"](); g["export_body"]()
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")
SCENE = "Coupe"

# (materials and the wheel come from the first car's script, so every car shares a wheel)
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

    def strip(self, a_points, b_points, color):
        """A ribbon between two matching lines of points."""
        self.grid([a_points, b_points], lambda i, j: color)

    def make(self, name, collection, smooth_angle=26):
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
# Key cross-sections, front to back: y; heights of the floor, the lower door, the widest
# point, the crease, the shoulder (belt line) and the deck (hood/trunk middle); then the
# half-widths of the rocker, lower door, widest point, crease and shoulder.
KEYS = [
    (8.66, 0.70, 0.95, 1.25, 1.45, 1.55, 1.58, 2.85, 3.00, 3.05, 3.02, 2.96),  # bumper tip
    (8.58, 0.55, 1.00, 1.45, 1.75, 1.85, 1.90, 3.10, 3.25, 3.30, 3.28, 3.22),  # bumper top edge
    (8.47, 0.52, 1.10, 1.80, 2.80, 2.88, 2.92, 3.20, 3.36, 3.40, 3.38, 3.33),  # hood's front edge
    (8.20, 0.50, 1.20, 2.00, 2.88, 2.98, 3.03, 3.25, 3.42, 3.46, 3.43, 3.36),
    (7.00, 0.50, 1.35, 2.20, 2.95, 3.12, 3.20, 3.27, 3.46, 3.50, 3.45, 3.36),
    (5.40, 0.50, 1.45, 2.30, 3.00, 3.25, 3.34, 3.28, 3.50, 3.53, 3.46, 3.35),  # front axle
    (3.40, 0.50, 1.50, 2.35, 3.05, 3.42, 3.50, 3.26, 3.46, 3.50, 3.46, 3.33),  # windshield foot
    (0.00, 0.50, 1.50, 2.38, 3.08, 3.48, 3.54, 3.25, 3.45, 3.49, 3.46, 3.32),
    (-3.00, 0.50, 1.52, 2.40, 3.10, 3.54, 3.60, 3.26, 3.46, 3.50, 3.46, 3.33),
    (-5.10, 0.52, 1.55, 2.42, 3.12, 3.58, 3.64, 3.28, 3.50, 3.53, 3.47, 3.34),  # rear axle
    (-7.40, 0.56, 1.58, 2.45, 3.12, 3.60, 3.66, 3.25, 3.46, 3.48, 3.43, 3.30),
    (-8.30, 0.62, 1.62, 2.45, 3.10, 3.58, 3.66, 3.16, 3.36, 3.38, 3.34, 3.20),  # trunk's back edge
    (-8.58, 0.70, 1.62, 2.42, 3.00, 3.36, 3.42, 3.04, 3.24, 3.26, 3.22, 3.08),  # tail panel top
    (-8.74, 0.78, 1.55, 2.20, 2.40, 2.55, 2.58, 2.92, 3.10, 3.12, 3.06, 2.94),  # rear bumper top
    (-8.84, 0.88, 1.40, 1.90, 2.10, 2.20, 2.22, 2.80, 2.98, 3.00, 2.95, 2.84),  # rear bumper face
]
FIELDS = ["zb", "zw", "zm", "zc", "zs", "zd", "wl", "ww", "wm", "wc", "ws"]


def body_at(y):
    """The lower body's numbers at y (eased between the key sections)."""
    return {name: keyed([(k[0], k[1 + f]) for k in KEYS], y) for f, name in enumerate(FIELDS)}


def half_points(y):
    """The right half of a cross-section as (x, z), from the floor's edge round to the
    middle of the deck: under the sill, the sill, the lower door, the widest point, the
    crease, the shoulder, then the deck curving up to the middle."""
    s = body_at(y)
    low = s["zw"] - s["zb"]
    return [
        (s["wl"] - 0.32, s["zb"]),
        (s["wl"], s["zb"] + min(0.16, low * 0.3)),
        (s["wl"] + 0.06, s["zb"] + min(0.42, low * 0.7)),
        (s["ww"], s["zw"]),
        (s["wm"], s["zm"]),
        (s["wc"], s["zc"]),
        (s["ws"], s["zs"]),
        (s["ws"] - 0.28, s["zd"] - 0.04),
        (s["ws"] * 0.62, s["zd"]),
        (s["ws"] * 0.25, s["zd"] + 0.06),
        (0.0, s["zd"] + 0.08),
    ]


SHOULDER = 6  # (the shoulder's index in half_points)


def body_x(y, z):
    """How far out the body's side is at height z (between the floor and the shoulder)."""
    pts = half_points(y)[: SHOULDER + 1]
    for (xa, za), (xb, zb) in zip(pts, pts[1:]):
        if za <= z <= zb and zb > za:
            return xa + (xb - xa) * (z - za) / (zb - za)
    return pts[-1][0] if z > pts[-1][1] else pts[0][0]


def body_top(y, x):
    """The height of the deck (hood, trunk) at distance x from the middle."""
    pts = half_points(y)[SHOULDER:]
    x = abs(x)
    for (xa, za), (xb, zb) in zip(pts, pts[1:]):
        if xb <= x <= xa and xa > xb:
            return za + (zb - za) * (xa - x) / (xa - xb)
    return pts[-1][1] if x < pts[-1][0] else pts[0][1]


def body_stations():
    ys = []
    for a, b in zip(KEYS, KEYS[1:]):
        n = max(1, int(math.ceil((a[0] - b[0]) / 0.5)))
        ys += [a[0] - (a[0] - b[0]) * i / n for i in range(n)]
    ys.append(KEYS[-1][0])
    return ys


def body_section(y):
    half = half_points(y)
    right = [(x, y, z) for x, z in half[:-1]]
    left = [(-x, y, z) for x, z in reversed(half[:-1])]
    return [(0, y, half[0][1])] + right + [(0, y, half[-1][1])] + left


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
WS_FOOT, ROOF_FRONT, ROOF_BACK, REAR_FOOT = 3.40, 0.60, -2.40, -5.40
ROOF = 5.22
TOP_HALF = 2.42


def belt_z(y):
    return body_at(y)["zs"] - 0.02


def belt_half(y):
    return keyed([(WS_FOOT, 3.12), (2.4, 3.2), (-3.0, 3.22), (REAR_FOOT, 3.12)], y)


def top_z(y):
    if y >= ROOF_FRONT:  # the windshield, bowed a little
        t = (WS_FOOT - y) / (WS_FOOT - ROOF_FRONT)
        z0 = belt_z(WS_FOOT) + 0.02
        return z0 + (ROOF - z0) * (1 - (1 - t) ** 1.25)
    if y <= ROOF_BACK:  # the rear window
        t = (y - REAR_FOOT) / (ROOF_BACK - REAR_FOOT)
        z0 = belt_z(REAR_FOOT) + 0.02
        return z0 + (ROOF - z0) * (1 - (1 - t) ** 1.4)
    t = (y - ROOF_BACK) / (ROOF_FRONT - ROOF_BACK)
    return ROOF + 0.04 * math.sin(math.pi * t)


def top_half(y):
    """How far out the roof edge (the top of the side) is: at the windshield and rear
    window it runs out to the belt line at their feet (the A- and C-pillars)."""
    if y >= ROOF_FRONT:
        t = (WS_FOOT - y) / (WS_FOOT - ROOF_FRONT)
        return belt_half(y) + (TOP_HALF - belt_half(y)) * t ** 0.85
    if y <= ROOF_BACK:
        t = (y - REAR_FOOT) / (ROOF_BACK - REAR_FOOT)
        return belt_half(y) + (TOP_HALF - belt_half(y)) * t ** 0.85
    return TOP_HALF


def side_point(side, y, t, out=0.0):
    """A point on the glasshouse's side: t = 0 at the belt line, 1 at the roof edge;
    out lifts it off the surface."""
    zb, zt = belt_z(y), top_z(y)
    wb, wt = belt_half(y), top_half(y)
    bow = 0.035
    x = wb + (wt - wb) * t + bow * math.sin(math.pi * t)
    z = zb + (zt - zb) * t
    dx, dz = (wt - wb) + bow * math.pi * math.cos(math.pi * t), (zt - zb)
    length = math.hypot(dx, dz) or 1
    nx, nz = dz / length, -dx / length
    return (side * (x + nx * out), y, z + nz * out)


SIDE_T = [0.0, 0.3, 0.6, 0.9, 1.0]  # rows up the side (to the roof edge)


def glasshouse_section(y):
    zt = top_z(y)
    wt = top_half(y)
    right = [side_point(1, y, t) for t in SIDE_T] + [(wt * 0.62, y, zt + 0.03), (wt * 0.28, y, zt + 0.05)]
    right = [(belt_half(y) - 0.05, y, belt_z(y) - 0.3)] + right  # (a skirt down into the body)
    left = [(-x, yy, z) for x, yy, z in right]
    return left + [(0, y, zt + 0.06)] + list(reversed(right))


def glasshouse_stations():
    ys = []
    for a, b, step in ((WS_FOOT, ROOF_FRONT, 0.28), (ROOF_FRONT, ROOF_BACK, 0.5), (ROOF_BACK, REAR_FOOT, 0.28)):
        n = max(1, int(math.ceil((a - b) / step)))
        ys += [a - (a - b) * i / n for i in range(n)]
    ys.append(REAR_FOOT)
    return ys


def glasshouse(m):
    ys = glasshouse_stations()
    rows = [glasshouse_section(y) for y in ys]
    n = len(rows[0])
    side_cols = len(SIDE_T)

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
    """Glass laid on the glasshouse's sides: the frameless door glass (its front follows
    the A-pillar down), a thin black divider, and the rear side window, whose back edge
    rakes down and hooks forward at the bottom. Black seals along the belt line."""
    lift = 0.022

    def panel(side, y0, y1, t_lo, t_hi, color, steps=10, rows=4, out=lift):
        grid = []
        for i in range(steps + 1):
            y = y0 + (y1 - y0) * i / steps
            lo, hi = t_lo(y), t_hi(y)
            grid.append([side_point(side, y, lo + (hi - lo) * k / rows, out) for k in range(rows + 1)])
        m.grid(grid, lambda i, j: color)

    def quarter_hi(y):  # the back edge: rakes down from the top...
        return 0.88 if y > -2.35 else max(0.3, 0.88 - (-2.35 - y) / 1.2 * 0.58)

    def quarter_lo(y):  # ...and hooks forward at the bottom
        return 0.06 if y > -3.3 else min(0.3, 0.06 + (-3.3 - y) / 0.25 * 0.24)

    for side in (-1, 1):
        panel(side, 3.3, -1.0, lambda y: 0.06, lambda y: 0.88, "Glass", steps=16)
        panel(side, -1.0, -1.2, lambda y: 0.06, lambda y: 0.88, "Trim", steps=1)
        panel(side, -1.2, -3.55, quarter_lo, quarter_hi, "Glass", steps=14)
        # the belt seal: a black strip under the glass, door to rear window
        panel(side, 3.35, -3.6, lambda y: 0.0, lambda y: 0.06, "Trim", steps=18, rows=1, out=0.03)


# --- the details -----------------------------------------------------------------------

def rounded_box(m, center, size, color, radius=0.05, turn=None):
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


def disc(m, center, normal, radius, depth, color, segments=16):
    """A round disc (a short cylinder) facing along normal."""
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


def face_frame(foot, top, toward):
    """A leaning face's frame: up along it, its normal pointing toward +Y or -Y."""
    up = (Vector(top) - Vector(foot)).normalized()
    n = Vector((0, up.z, -up.y)) * toward
    return up, n, Matrix((Vector((1, 0, 0)), up, n)).transposed()


def side_line(m, side, pts, width=0.035, color="Well", out=0.012, steps=6):
    """A thin dark line on the body's side through (y, z) points (a shut line, a gap)."""
    dense = []
    for (ya, za), (yb, zb) in zip(pts, pts[1:]):
        for k in range(steps):
            t = k / steps
            dense.append((ya + (yb - ya) * t, za + (zb - za) * t))
    dense.append(pts[-1])
    a, b = [], []
    for i, (y, z) in enumerate(dense):
        j = min(i + 1, len(dense) - 1)
        k = max(i - 1, 0)
        dy, dz = dense[j][0] - dense[k][0], dense[j][1] - dense[k][1]
        length = math.hypot(dy, dz) or 1
        py, pz = -dz / length * width / 2, dy / length * width / 2
        a.append((side * (body_x(y + py, z + pz) + out), y + py, z + pz))
        b.append((side * (body_x(y - py, z - pz) + out), y - py, z - pz))
    m.strip(a, b, color)


def top_line(m, pts, width=0.035, color="Well", out=0.012, steps=6):
    """A thin dark line on the deck through (x, y) points (hood and trunk shut lines)."""
    dense = []
    for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
        for k in range(steps):
            t = k / steps
            dense.append((xa + (xb - xa) * t, ya + (yb - ya) * t))
    dense.append(pts[-1])
    a, b = [], []
    for i, (x, y) in enumerate(dense):
        j = min(i + 1, len(dense) - 1)
        k = max(i - 1, 0)
        dx, dy = dense[j][0] - dense[k][0], dense[j][1] - dense[k][1]
        length = math.hypot(dx, dy) or 1
        px, py = -dy / length * width / 2, dx / length * width / 2
        a.append((x + px, y + py, body_top(y + py, x + px) + out))
        b.append((x - px, y - py, body_top(y - py, x - px) + out))
    m.strip(a, b, color)


def front_end(m):
    # The headlight face: from the bumper's top up to the hood's edge, nearly upright.
    foot, top = (0, 8.58, 1.9), (0, 8.47, 2.92)
    up, n, lean = face_frame(foot, top, 1)

    def on_face(x, z, out=0.02):
        t = (z - foot[2]) / (top[2] - foot[2])
        y = foot[1] + (top[1] - foot[1]) * t
        return Vector((x, y, z)) + n * out

    for side in (-1, 1):
        # one dark housing a side, two round lamps in it: a chrome reflector each with a
        # bright lens in the middle (the outer lamp a little bigger)
        rounded_box(m, on_face(side * 2.05, 2.42, 0.0), (2.02, 0.8, 0.1), "Trim", 0.06, lean)
        for cx, r in ((2.55, 0.31), (1.62, 0.28)):
            c = on_face(side * cx, 2.42, 0.05)
            disc(m, c, n, r, 0.03, "Chrome")
            disc(m, c + n * 0.02, n, r * 0.6, 0.04, "Headlight")
        # the twin grille between the lamps (our own shape: two rounded slots)
        rounded_box(m, on_face(side * 0.46, 2.4, 0.04), (0.64, 0.62, 0.1), "Chrome", 0.12, lean)
        rounded_box(m, on_face(side * 0.46, 2.4, 0.08), (0.5, 0.5, 0.06), "Trim", 0.1, lean)
        for k in range(3):  # slats
            rounded_box(m, on_face(side * 0.46, 2.24 + k * 0.16, 0.11), (0.46, 0.035, 0.03), "Chrome", 0.01, lean)
        # amber indicators in the bumper's top corners, wrapping round
        rounded_box(m, (side * 2.82, 8.6, 1.74), (0.62, 0.14, 0.18), "Indicator", 0.05, Matrix.Rotation(math.radians(-22 * side), 3, "Z"))
        # side intakes with round fog lights
        rounded_box(m, (side * 2.08, 8.66, 0.95), (1.1, 0.1, 0.38), "Trim", 0.08)
        disc(m, (side * 2.12, 8.69, 0.95), (0, 1, 0), 0.15, 0.04, "Chrome", 12)
        disc(m, (side * 2.12, 8.71, 0.95), (0, 1, 0), 0.11, 0.04, "Fog", 12)
    rounded_box(m, (0, 8.69, 1.45), (5.4, 0.08, 0.13), "Trim", 0.04)      # rubbing strip across
    rounded_box(m, (0, 8.67, 0.95), (1.8, 0.1, 0.42), "Trim", 0.08)       # center intake
    for k in range(3):
        rounded_box(m, (0, 8.71, 0.83 + k * 0.12), (1.7, 0.03, 0.025), "Chrome", 0.01)
    rounded_box(m, (0, 8.45, 0.5), (5.7, 0.55, 0.1), "Trim", 0.04)        # splitter
    # hood shut lines: across the front and along both fenders; a black cowl at the
    # windshield's foot
    top_line(m, [(-3.0, 8.36), (3.0, 8.36)])
    for side in (-1, 1):
        top_line(m, [(side * 3.02, 8.36), (side * 3.06, 6.0), (side * 3.04, 3.55)])
    rounded_box(m, (0, 3.42, body_top(3.42, 0) + 0.02), (6.0, 0.3, 0.06), "Trim", 0.02)


def sides(m):
    for side in (-1, 1):
        # door shut lines: the front edge, the bottom, the back edge
        side_line(m, side, [(3.36, 0.72), (3.36, 2.9), (3.3, 3.4)])
        side_line(m, side, [(3.36, 0.72), (-1.7, 0.72)])
        side_line(m, side, [(-1.7, 0.72), (-1.68, 2.9), (-1.6, 3.48)])
        # the side molding: a black strip between the wheels at bumper-strip height
        side_line(m, side, [(3.95, 1.8), (-3.65, 1.8)], width=0.15, color="Trim", out=0.02, steps=14)
        # the door handle, the mirror (an aero shape on a short stalk)
        rounded_box(m, (side * (body_x(-1.25, 3.12) + 0.04), -1.25, 3.12), (0.08, 0.5, 0.09), "Trim", 0.03)
        rounded_box(m, (side * 3.36, 3.0, 3.52), (0.3, 0.26, 0.14), "Paint", 0.05)
        twist = Matrix.Rotation(math.radians(10 * side), 3, "Z")
        rounded_box(m, (side * 3.7, 2.96, 3.72), (0.56, 0.28, 0.34), "Paint", 0.1, twist)
        rounded_box(m, (side * 3.72, 2.81, 3.72), (0.46, 0.03, 0.26), "Trim", 0.04, twist)
        # black sills
        side_line(m, side, [(3.95, 0.58), (-3.65, 0.58)], width=0.14, color="Trim", out=0.01, steps=14)
    # the fuel flap, on the right rear quarter
    side_line(m, 1, [(-6.15, 2.78), (-6.15, 3.18), (-6.6, 3.18), (-6.6, 2.78), (-6.15, 2.78)], width=0.03, steps=2)


def rear_end(m):
    # The tail panel: from the bumper's top up to the trunk's edge, nearly upright.
    foot, top = (0, -8.74, 2.58), (0, -8.58, 3.42)
    up, n, lean = face_frame(foot, top, -1)

    def on_face(x, z, out=0.02):
        t = (z - foot[2]) / (top[2] - foot[2])
        y = foot[1] + (top[1] - foot[1]) * t
        return Vector((x, y, z)) + n * out

    for side in (-1, 1):
        # two-tone taillights: red across, a darker band, amber and white segments inside
        rounded_box(m, on_face(side * 1.86, 2.96, 0.0), (2.36, 0.58, 0.1), "Taillight", 0.05, lean)
        rounded_box(m, on_face(side * 1.86, 2.95, 0.04), (2.34, 0.04, 0.06), "Trim", 0.01, lean)
        rounded_box(m, on_face(side * 1.32, 2.81, 0.04), (0.5, 0.22, 0.05), "Indicator", 0.03, lean)
        rounded_box(m, on_face(side * 0.92, 2.81, 0.04), (0.3, 0.22, 0.05), "Chrome", 0.03, lean)
        # ...wrapping onto the rear quarters
        rounded_box(m, (side * 3.12, -8.42, 2.96), (0.12, 0.42, 0.52), "Taillight", 0.04, Matrix.Rotation(math.radians(38 * side), 3, "Z"))
    rounded_box(m, (0, -8.87, 1.95), (5.3, 0.08, 0.13), "Trim", 0.04)     # rubbing strip across
    rounded_box(m, (0, -8.87, 1.38), (2.0, 0.08, 0.5), "Trim", 0.05)      # plate
    rounded_box(m, (0, -8.55, 0.68), (5.4, 0.7, 0.18), "Trim", 0.05)      # diffuser
    for x in (-2.02, -1.6):  # twin tips on the left
        disc(m, (x, -8.62, 0.66), (0, -1, 0), 0.14, 0.42, "Chrome", 12)
        disc(m, (x, -9.03, 0.66), (0, -1, 0), 0.1, 0.02, "Well", 12)
    # an M-style lip on the trunk's edge
    m.grid([[(-3.0, -7.95, body_top(-7.95, 3.0)), (3.0, -7.95, body_top(-7.95, 3.0))],
            [(-3.05, -8.38, body_top(-8.3, 3.0) + 0.14), (3.05, -8.38, body_top(-8.3, 3.0) + 0.14)]], lambda i, j: "Paint")
    m.grid([[(-3.05, -8.38, body_top(-8.3, 3.0) + 0.14), (3.05, -8.38, body_top(-8.3, 3.0) + 0.14)],
            [(-3.05, -8.45, body_top(-8.3, 3.0) - 0.04), (3.05, -8.45, body_top(-8.3, 3.0) - 0.04)]], lambda i, j: "Paint")
    # trunk shut lines: across behind the rear window and along both sides
    top_line(m, [(-2.95, -5.62), (2.95, -5.62)])
    for side in (-1, 1):
        top_line(m, [(side * 2.98, -5.62), (side * 3.0, -8.25)])


# --- wheel arches ----------------------------------------------------------------------

def cut_wheel_arches(obj, collection, radius=WHEEL_RADIUS + 0.16):
    cutters = []
    for y in (FRONT_AXLE, REAR_AXLE):
        for side in (-1, 1):
            m = Mesh()
            seg = 28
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
    smooth(obj, 26)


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
        smooth(o, 26 if name in ("Paint", "Glass", "Well") else 30)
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


def render_previews(prefix="coupe_v4", paint=(36, 90, 176)):
    """Front three-quarter, side and rear three-quarter shots into CarArt/ (in the
    references' blue)."""
    scene = bpy.data.scenes[SCENE]
    lin = base["lin"]
    mat = bpy.data.materials.get("Paint")
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*[lin(c) for c in paint], 1)
    bsdf.inputs["Roughness"].default_value = 0.28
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
    target = Vector((0, 0, 2.2))
    paths = []
    for name, eye in (("front", Vector((-15, 21, 5.5))), ("side", Vector((26, 0.5, 3.0))), ("rear", Vector((16, -20, 6.0)))):
        cam.location = eye
        cam.rotation_euler = (target - eye).to_track_quat("-Z", "Y").to_euler()
        path = os.path.join(HERE, f"{prefix}_{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True, scene=scene.name)
        paths.append(path)
    return paths
