# The test track: a low-poly figure-8 after the user's reference: grey asphalt with
# white edge lines, red and white curbs on the corners, an overpass where the track
# crosses itself (embankments with concrete sides, a deck over the underpass, guard
# rails), a grass field with low-poly trees and rocks, tire walls on the tight corners,
# a white fence round it all and a lake past the fence.
#
# 1 Blender unit = 1 stud, z up. Roblox has (x, y, z) here as (x, z, -y).
# Writes the art as one mesh per color (Track_<Color>, out/TrackPack.fbx) and
# src/server/Track/Layout.lua: where each mesh goes, the invisible collision boxes
# (Road, Ground, Wall, Prop) and the starting grid.
#
# Live Blender (MCP):  exec(open(path).read(), {"__file__": path}); build(); export()
import bpy, bmesh, math, os, random
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")
LAYOUT = os.path.normpath(os.path.join(HERE, "..", "src", "server", "Track", "Layout.lua"))
SCENE = "TestTrack"
PACK_ID = 84095112937932  # the uploaded TrackPack.fbx (a Model asset)
MESH_ROTATION = (0, 180, 0)  # (uploads come in turned round)

ROAD_W = 34.0
ROAD_TOP = 0.25  # the asphalt stands this far over the grass
LINE_W = 0.9
CURB_W = 3.2
CURB_UP = 0.15
CURB_RADIUS = 170.0  # corners tighter than this get curbs
STEP = 5.0  # studs between road samples
DECK_HALF = 25.0  # half the bridge's span over the underpass, along its road
DECK_THICK = 2.0
RAIL_H = 3.0

# The track's centerline, in driving order (x, y, height of the road above the grass).
# It runs up onto the bridge heading north-east, round the east loop, under the bridge
# heading north-west, round the west loop (the start straight runs south down its
# far side) and back to the bridge.
PLAN = [
    (-200, -200, 0), (-90, -90, 10), (0, 0, 14), (90, 90, 10), (190, 190, 0),
    (290, 270, 0), (410, 270, 0), (495, 170, 0), (470, 40, 0), (380, -40, 0),
    (330, -150, 0), (230, -215, 0), (110, -110, 0), (0, 0, 0), (-110, 110, 0),
    (-210, 215, 0), (-330, 270, 0), (-460, 230, 0), (-520, 110, 0), (-500, -40, 0),
    (-450, -190, 0), (-350, -275, 0), (-260, -260, 0),
]
START_NEAR = (-492, -60)  # the start line goes at the sample nearest here
# The paddock: a concrete pad in the west loop's infield, beside the start straight,
# where players appear on foot and spawn their cars. (center x, y, half size)
PADDOCK = (-430, 20, 30)
FENCE_MARGIN = 72
LAKE = (640, 860)  # the lake's west and east edges (past the fence on the east)

COLORS = {
    "Grass": (114, 180, 84),
    "Asphalt": (88, 90, 96),
    "Line": (238, 238, 236),
    "Checker": (34, 34, 38),
    "CurbRed": (214, 56, 50),
    "CurbWhite": (240, 240, 238),
    "Concrete": (178, 180, 184),
    "Rail": (156, 162, 170),
    "Fence": (236, 236, 232),
    "Trunk": (122, 88, 60),
    "LeafA": (80, 152, 66),
    "LeafB": (104, 174, 74),
    "Rock": (142, 144, 150),
    "Tire": (36, 36, 40),
    "Water": (70, 160, 216),
    "Bank": (204, 184, 128),
}
MATERIALS = {"Water": ("SmoothPlastic", 0.18)}


def lin(c):
    c = c / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(name):
    m = bpy.data.materials.get("T_" + name)
    if m:
        return m
    m = bpy.data.materials.new("T_" + name)
    rgb = [lin(v) for v in COLORS[name]]
    m.diffuse_color = (*rgb, 1)
    try:
        m.use_nodes = True
    except Exception:
        pass
    if m.node_tree:
        bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (*rgb, 1)
            bsdf.inputs["Roughness"].default_value = 0.25 if name == "Water" else 0.8
    return m


class Sheet:
    """Faces of one color. Faces are wound counter-clockwise seen from outside (Roblox
    draws only the front), so nothing here recalculates normals."""

    def __init__(self, color):
        self.color = color
        self.verts = []
        self.faces = []

    def face(self, pts):
        base = len(self.verts)
        self.verts.extend(Vector(p) for p in pts)
        self.faces.append(list(range(base, base + len(pts))))

    def box(self, c, ux, uy, uz, hx, hy, hz):
        """An oriented box: center, right-handed unit axes, half sizes."""
        c = Vector(c)
        ux, uy, uz = Vector(ux) * hx, Vector(uy) * hy, Vector(uz) * hz
        k = [c - ux - uy - uz, c + ux - uy - uz, c + ux + uy - uz, c - ux + uy - uz,
             c - ux - uy + uz, c + ux - uy + uz, c + ux + uy + uz, c - ux + uy + uz]
        for f in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            self.face([k[i] for i in f])

    def cylinder(self, c, r, h, n, start=0.0):
        cx, cy, cz = c
        b = [(cx + r * math.cos(start + 2 * math.pi * k / n), cy + r * math.sin(start + 2 * math.pi * k / n), cz) for k in range(n)]
        t = [(x, y, cz + h) for x, y, _ in b]
        for k in range(n):
            j = (k + 1) % n
            self.face([b[k], b[j], t[j], t[k]])
        self.face(t)
        self.face(list(reversed(b)))

    def blob(self, c, r, squash, jitter, rng, subdiv=1):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1.0)
        moved = {}
        for v in bm.verts:
            key = tuple(round(x, 4) for x in v.co)
            if key not in moved:
                moved[key] = 1 + rng.uniform(-jitter, jitter)
            v.co = Vector((v.co.x * r * moved[key], v.co.y * r * moved[key], v.co.z * r * squash * moved[key])) + Vector(c)
        for f in bm.faces:
            self.face([v.co.copy() for v in f.verts])
        bm.free()

    def make(self, collection):
        me = bpy.data.meshes.new("Track_" + self.color)
        bm = bmesh.new()
        bv = [bm.verts.new(p) for p in self.verts]
        for f in self.faces:
            try:
                bm.faces.new([bv[i] for i in f])
            except ValueError:
                pass
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(material(self.color))
        obj = bpy.data.objects.new("Track_" + self.color, me)
        collection.objects.link(obj)
        return obj


class Track:
    def __init__(self):
        self.sheets = {}
        self.boxes = []  # (center, ux, uy, uz, size(x, y, z), kind) in Blender space
        self.spawns = []
        self.rng = random.Random(7)

    def sheet(self, color):
        if color not in self.sheets:
            self.sheets[color] = Sheet(color)
        return self.sheets[color]

    def collide(self, c, ux, uy, uz, size, kind):
        self.boxes.append((Vector(c), Vector(ux), Vector(uy), Vector(uz), size, kind))


# --- the centerline ---------------------------------------------------------------------

def catmull(p0, p1, p2, p3, t):
    t2, t3 = t * t, t * t * t
    return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)


def centerline():
    pts = [Vector(p) for p in PLAN]
    n = len(pts)
    fine = []
    for i in range(n):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
        for s in range(80):
            fine.append(catmull(p0, p1, p2, p3, s / 80))
    # resample by length
    out = [fine[0]]
    acc = 0.0
    for a, b in zip(fine, fine[1:] + fine[:1]):
        seg = (b - a).length
        while acc + seg >= STEP:
            t = (STEP - acc) / seg
            a = a + (b - a) * t
            seg = (b - a).length
            out.append(a)
            acc = 0.0
        acc += seg
    if (out[-1] - out[0]).length < STEP * 0.5:
        out.pop()
    for p in out:  # the spline overshoots below the grass at the foot of a ramp
        p.z = max(p.z, 0.0)
    return out


def frames(points):
    """Per sample: position, unit tangent, unit right (flat), signed curvature."""
    n = len(points)
    res = []
    for i in range(n):
        a, b = points[i - 1], points[(i + 1) % n]
        t = (b - a).normalized()
        flat = Vector((t.x, t.y, 0)).normalized()
        right = Vector((flat.y, -flat.x, 0))
        res.append([points[i], t, right, 0.0])
    for i in range(n):
        t0, t1 = res[i - 1][1], res[(i + 1) % n][1]
        a0, a1 = math.atan2(t0.y, t0.x), math.atan2(t1.y, t1.x)
        d = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
        res[i][3] = d / (2 * STEP)
    return res


# --- the road ---------------------------------------------------------------------------

def build_road(track):
    pts = centerline()
    fr = frames(pts)
    n = len(fr)
    total = n * STEP
    print("track length", round(total), "studs,", n, "samples, tightest radius",
          round(min(1 / max(abs(f[3]), 1e-6) for f in fr)))

    # the bridge: samples over the underpass (the high pass through the crossing)
    deck = [False] * n
    centre = min(range(n), key=lambda i: (fr[i][0].xy.length if fr[i][0].z > 8 else 1e9))
    for i in range(n):
        d = min(abs(i - centre), n - abs(i - centre)) * STEP
        deck[i] = d <= DECK_HALF
    # curbs on the corners, smoothed so they come in runs
    tight = [abs(f[3]) > 1 / CURB_RADIUS for f in fr]
    curb = [any(tight[(i + k) % n] for k in range(-3, 4)) and not fr[i][0].z > 1 for i in range(n)]
    start = min(range(n), key=lambda i: (fr[i][0].xy - Vector(START_NEAR)).length)
    track.start = start

    half = ROAD_W / 2
    for i in range(n):
        j = (i + 1) % n
        (p0, t0, r0, _), (p1, t1, r1, _) = fr[i], fr[j]
        z0, z1 = p0.z + ROAD_TOP, p1.z + ROAD_TOP

        def at(p, r, off, z):
            q = p + r * off
            return Vector((q.x, q.y, z))

        def strip(a, b, color, up0=0.0, up1=0.0):
            track.sheet(color).face([at(p0, r0, a, z0 + up0), at(p0, r0, b, z0 + up0), at(p1, r1, b, z1 + up1), at(p1, r1, a, z1 + up1)])

        # asphalt between two white edge lines (a checkered band at the start line)
        strip(-half, -half + LINE_W, "Line")
        strip(half - LINE_W, half, "Line")
        if i == start or i == (start + 1) % n:
            cols = 13
            w = (ROAD_W - 2 * LINE_W) / cols
            for row in range(2):
                for c in range(cols):
                    a = -half + LINE_W + c * w
                    color = "Checker" if (c + row + (i - start)) % 2 == 0 else "Line"
                    f0, f1 = row / 2, (row + 1) / 2
                    q = [at(p0.lerp(p1, f0), r0.lerp(r1, f0), a, z0 + (z1 - z0) * f0),
                         at(p0.lerp(p1, f0), r0.lerp(r1, f0), a + w, z0 + (z1 - z0) * f0),
                         at(p0.lerp(p1, f1), r0.lerp(r1, f1), a + w, z0 + (z1 - z0) * f1),
                         at(p0.lerp(p1, f1), r0.lerp(r1, f1), a, z0 + (z1 - z0) * f1)]
                    track.sheet(color).face(q)
        else:
            strip(-half + LINE_W, half - LINE_W, "Asphalt")

        # curbs: alternating red and white blocks just outside the lines
        outer = half
        if curb[i] and curb[j]:
            color = "CurbRed" if (i // 1) % 2 == 0 else "CurbWhite"
            for side in (-1, 1):
                a, b = (half, half + CURB_W) if side > 0 else (-half - CURB_W, -half)
                strip(a, b, color, CURB_UP, CURB_UP)
                # the face toward the road
                e = half if side > 0 else -half
                lo0, lo1, hi0, hi1 = at(p0, r0, e, z0), at(p1, r1, e, z1), at(p0, r0, e, z0 + CURB_UP), at(p1, r1, e, z1 + CURB_UP)
                if side > 0:
                    track.sheet(color).face([lo0, lo1, hi1, hi0])
                else:
                    track.sheet(color).face([lo0, hi0, hi1, lo1])
            outer = half + CURB_W

        # sides: down to the grass, or to the deck's underside on the bridge
        bottom0 = z0 - DECK_THICK if deck[i] else 0.0
        bottom1 = z1 - DECK_THICK if deck[j] else 0.0
        top_up = CURB_UP if (curb[i] and curb[j]) else 0.0
        side_color = "Concrete" if max(p0.z, p1.z) > 0.5 else "Asphalt"
        R0, R1 = at(p0, r0, outer, z0 + top_up), at(p1, r1, outer, z1 + top_up)
        L0, L1 = at(p0, r0, -outer, z0 + top_up), at(p1, r1, -outer, z1 + top_up)
        Rb0, Rb1 = at(p0, r0, outer, bottom0), at(p1, r1, outer, bottom1)
        Lb0, Lb1 = at(p0, r0, -outer, bottom0), at(p1, r1, -outer, bottom1)
        track.sheet(side_color).face([R0, Rb0, Rb1, R1])
        track.sheet(side_color).face([L0, L1, Lb1, Lb0])
        if deck[i] and deck[j]:
            track.sheet("Concrete").face([Lb0, Lb1, Rb1, Rb0])  # underside
        # the abutments: the embankment's end faces either side of the underpass
        if deck[j] and not deck[i]:
            g0, g1 = at(p1, r1, -outer, 0.0), at(p1, r1, outer, 0.0)
            track.sheet("Concrete").face([g0, at(p1, r1, -outer, z1 - DECK_THICK), at(p1, r1, outer, z1 - DECK_THICK), g1])
        if deck[i] and not deck[j]:
            g0, g1 = at(p0, r0, -outer, 0.0), at(p0, r0, outer, 0.0)
            track.sheet("Concrete").face([g0, g1, at(p0, r0, outer, z0 - DECK_THICK), at(p0, r0, -outer, z0 - DECK_THICK)])

        # collision: one box per sample along the road, a little long so curves close up.
        # Collision boxes are (center, right, up, back): right x up = back, as in Roblox.
        Z = Vector((0, 0, 1))
        mid = (p0 + p1) / 2
        along = p1 - p0
        length = along.length + 2.0
        back = -along.normalized()
        right = Z.cross(back).normalized()
        up = back.cross(right)
        top = (z0 + z1) / 2
        if deck[i] or (p0.z <= 0.5 and p1.z <= 0.5):
            thick = 2.0
        else:
            thick = top + 1.0  # the embankment is solid down to the grass
        c = Vector((mid.x, mid.y, top)) - up * (thick / 2)
        track.collide(c, right, up, back, (2 * outer, thick, length), "Road")

        # guard rails along the raised road (art boxes are (center, right, along, up))
        if p0.z > 1.2 and p1.z > 1.2:
            for side in (-1, 1):
                e0, e1 = at(p0, r0, side * (outer - 0.3), z0), at(p1, r1, side * (outer - 0.3), z1)
                d = e1 - e0
                ax = d.normalized()
                rgt = ax.cross(Z).normalized()
                up2 = rgt.cross(ax)
                for hgt in (1.5, 2.6):
                    track.sheet("Rail").box((e0 + e1) / 2 + Z * hgt, rgt, ax, up2, 0.15, d.length / 2 + 0.05, 0.28)
                if i % 2 == 0:
                    flat = Vector((ax.x, ax.y, 0)).normalized()
                    track.sheet("Rail").box(e0 + Z * 1.45, flat.cross(Z), flat, Z, 0.22, 0.22, 1.45)
                track.collide((e0 + e1) / 2 + Z * (RAIL_H / 2), rgt, Z, rgt.cross(Z), (0.6, RAIL_H, d.length + 1.0), "Wall")
    track.frames = fr
    track.deck = deck
    track.curb = curb
    return fr


# --- around the road --------------------------------------------------------------------

def near_road(track, p, clearance):
    for f in track.frames[::2]:
        if (f[0].xy - Vector(p[:2])).length < clearance:
            return True
    return False


def build_grid(track):
    fr = track.frames
    n = len(fr)
    s = track.start
    for k in range(8):
        i = (s - 4 - k * 4) % n  # 20 studs apart, behind the line
        p, t, r, _ = fr[i]
        lateral = -8 if k % 2 == 0 else 8
        q = p + r * lateral
        yaw = math.degrees(math.atan2(-t.x, t.y))
        track.spawns.append((q.x, q.y, p.z + ROAD_TOP, yaw))
        # a white slot mark in front of each spot
        mark = p + r * lateral + t * 9.5
        flat = Vector((t.x, t.y, 0)).normalized()
        track.sheet("Line").box(Vector((mark.x, mark.y, p.z + ROAD_TOP + 0.08)), flat.cross(Vector((0, 0, 1))), flat, Vector((0, 0, 1)), 4.0, 0.35, 0.08)


def near_paddock(p, margin):
    cx, cy, h = PADDOCK
    return abs(p[0] - cx) < h + margin and abs(p[1] - cy) < h + margin


def build_paddock(track):
    """A low concrete slab with parking stripes along its west side."""
    cx, cy, h = PADDOCK
    top = 0.2
    X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
    track.sheet("Concrete").box((cx, cy, top / 2), X, Y, Z, h, h, top / 2)
    for k in range(-2, 3):  # stripes between five bays, running east-west
        y = cy + k * 11 + 5.5
        if abs(y - cy) < h - 2:
            track.sheet("Line").box((cx - h + 12, y, top + 0.06), X, Y, Z, 10, 0.3, 0.06)
    track.collide((cx, cy, top - 1.0), (1, 0, 0), (0, 0, 1), (0, -1, 0), (2 * h, 2.0, 2 * h), "Road")
    # players appear in the middle, facing west to the straight
    track.lobby = (cx, cy, top, 90.0)


def build_ground(track, bounds):
    x0, y0, x1, y1 = bounds
    g = track.sheet("Grass")
    gx0, gx1, gy0, gy1 = x0 - 180, LAKE[0], y0 - 200, y1 + 200
    g.face([(gx0, gy0, 0), (gx1, gy0, 0), (gx1, gy1, 0), (gx0, gy1, 0)])
    # the far shore past the lake
    g.face([(LAKE[1], gy0, 0), (LAKE[1] + 60, gy0, 0), (LAKE[1] + 60, gy1, 0), (LAKE[1], gy1, 0)])
    track.collide((((gx0 + LAKE[1] + 60) / 2), (gy0 + gy1) / 2, -1.0), (1, 0, 0), (0, 0, 1), (0, -1, 0),
                  (LAKE[1] + 60 - gx0, 2.0, gy1 - gy0), "Ground")
    # the lake: water a little down, sandy banks sloping to it
    w = track.sheet("Water")
    b = track.sheet("Bank")
    inset, deep = 14, -1.6
    w.face([(LAKE[0] + inset, gy0, deep), (LAKE[1] - inset, gy0, deep), (LAKE[1] - inset, gy1, deep), (LAKE[0] + inset, gy1, deep)])
    b.face([(LAKE[0], gy0, 0), (LAKE[0] + inset, gy0, deep), (LAKE[0] + inset, gy1, deep), (LAKE[0], gy1, 0)])
    b.face([(LAKE[1] - inset, gy0, deep), (LAKE[1], gy0, 0), (LAKE[1], gy1, 0), (LAKE[1] - inset, gy1, deep)])
    return gx0, gy0, LAKE[1] + 60, gy1


def build_fence(track, bounds):
    x0, y0, x1, y1 = bounds
    corners = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    up = Vector((0, 0, 1))
    for a, b in zip(corners, corners[1:] + corners[:1]):
        a, b = Vector((a[0], a[1], 0)), Vector((b[0], b[1], 0))
        d = b - a
        length = d.length
        ax = d.normalized()
        right = ax.cross(up)  # outward or inward, either is fine for a fence
        posts = int(length // 10)
        for k in range(posts + 1):
            p = a + ax * (k * length / posts)
            track.sheet("Fence").box(p + Vector((0, 0, 2.4)), right, ax, up, 0.3, 0.3, 2.4)
        for hgt in (1.6, 3.6):
            c = (a + b) / 2 + Vector((0, 0, hgt))
            track.sheet("Fence").box(c, right, ax, up, 0.14, length / 2, 0.22)
        track.collide((a + b) / 2 + Vector((0, 0, 4)), right, up, right.cross(up), (1.0, 8.0, length), "Wall")


def tire_walls(track):
    fr = track.frames
    n = len(fr)
    # the three tightest corners get a wall of tire stacks on the outside
    order = sorted(range(n), key=lambda i: -abs(fr[i][3]))
    picked = []
    for i in order:
        if fr[i][0].z > 1 or any(min(abs(i - j), n - abs(i - j)) < 30 for j in picked):
            continue
        picked.append(i)
        if len(picked) == 3:
            break
    up = Vector((0, 0, 1))
    for i in picked:
        p, t, r, k = fr[i]
        out = 1 if k > 0 else -1  # the outside of the bend (k > 0 turns left)
        pts = []
        for s in range(-6, 7):
            q = fr[(i + s) % n]
            pts.append(q[0] + q[2] * out * (ROAD_W / 2 + CURB_W + 12))
        for q in pts:
            for along in (-1.3, 1.3):
                base = q + fr[i][1] * along
                for level in range(3):
                    track.sheet("Tire").cylinder((base.x, base.y, level * 0.95), 1.25, 0.9, 8)
        for a, b in zip(pts, pts[1:]):
            d = b - a
            ax = d.normalized()
            right = ax.cross(up)
            track.collide((a + b) / 2 + Vector((0, 0, 1.5)), right, up, right.cross(up), (2.8, 3.0, d.length + 1.0), "Wall")
        track.tire_spots = getattr(track, "tire_spots", []) + pts


def scatter(track, bounds):
    x0, y0, x1, y1 = bounds
    rng = track.rng
    clear = ROAD_W / 2 + CURB_W + 14
    tires = getattr(track, "tire_spots", [])
    trees = []
    tries = 0
    while len(trees) < 240 and tries < 30000:
        tries += 1
        p = (rng.uniform(x0 + 12, x1 - 12), rng.uniform(y0 + 12, y1 - 12))
        if near_road(track, p, clear) or near_paddock(p, 14) or any((Vector(p) - Vector(q)).length < 20 for q in trees):
            continue
        if any((Vector(p) - q.xy).length < 18 for q in tires):
            continue
        trees.append(p)
    for (x, y) in trees:
        size = rng.uniform(0.85, 1.35)
        trunk_h = 7.5 * size
        track.sheet("Trunk").cylinder((x, y, -0.2), 0.9 * size, trunk_h + 0.4, 6, rng.uniform(0, 1))
        leaf = "LeafA" if rng.random() < 0.55 else "LeafB"
        track.sheet(leaf).blob((x, y, trunk_h + 4.5 * size), 7.2 * size, 0.85, 0.16, rng)
        if rng.random() < 0.6:
            ox, oy = rng.uniform(-3, 3) * size, rng.uniform(-3, 3) * size
            track.sheet(leaf).blob((x + ox, y + oy, trunk_h + 9.0 * size), 4.6 * size, 0.9, 0.18, rng)
        track.collide((x, y, trunk_h / 2), (1, 0, 0), (0, 0, 1), (0, -1, 0), (2.0 * size, trunk_h, 2.0 * size), "Prop")
    # rocks: some loose, and clusters by the bridge like the reference
    rocks = []
    for (cx, cy) in ((58, 0), (-58, 0), (0, 58), (0, -58)):  # between the crossing roads
        for _ in range(4):
            rocks.append((cx + rng.uniform(-10, 10), cy + rng.uniform(-10, 10), rng.uniform(2.5, 6.0)))
    while len(rocks) < 90:
        p = (rng.uniform(x0 + 10, x1 - 10), rng.uniform(y0 + 10, y1 - 10))
        if near_road(track, p, ROAD_W / 2 + CURB_W + 6) or near_paddock(p, 10) or any((Vector(p) - Vector(t)).length < 12 for t in trees):
            continue
        rocks.append((p[0], p[1], rng.uniform(1.5, 5.0)))
    for (x, y, s) in rocks:
        if near_road(track, (x, y), ROAD_W / 2 + CURB_W + s + 2):
            continue
        track.sheet("Rock").blob((x, y, s * 0.25), s, 0.62, 0.28, rng, subdiv=1)
        if s > 2.5:
            track.collide((x, y, s * 0.4), (1, 0, 0), (0, 0, 1), (0, -1, 0), (s * 1.5, s * 0.8, s * 1.5), "Prop")


# --- build, write and export ----------------------------------------------------------

def fresh_scene():
    scene = bpy.data.scenes.get(SCENE) or bpy.data.scenes.new(SCENE)
    if bpy.context.window:
        bpy.context.window.scene = scene
    for obj in list(scene.objects):
        me = obj.data if obj.type == "MESH" else None
        bpy.data.objects.remove(obj)
        if me and me.users == 0:
            bpy.data.meshes.remove(me)
    col = bpy.data.collections.get("TrackArt") or bpy.data.collections.new("TrackArt")
    if col.name not in scene.collection.children:
        scene.collection.children.link(col)
    return scene, col


def preview_stage(scene):
    """A sun, a sky and a camera for looking at it (not exported)."""
    sun = bpy.data.objects.new("TrackSun", bpy.data.lights.new("TrackSun", "SUN"))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(45), 0, math.radians(30))
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("TrackCam", bpy.data.cameras.new("TrackCam"))
    cam.data.lens = 28
    cam.data.clip_end = 5000
    scene.collection.objects.link(cam)
    scene.camera = cam
    world = scene.world or bpy.data.worlds.new("TrackWorld")
    scene.world = world
    try:
        world.use_nodes = True
    except Exception:
        pass
    bg = next((n for n in world.node_tree.nodes if n.type == "BACKGROUND"), None)
    if bg:
        bg.inputs[0].default_value = (0.55, 0.7, 0.9, 1)
        bg.inputs[1].default_value = 1.0


def aim(eye, target):
    cam = bpy.context.scene.camera
    eye, target = Vector(eye), Vector(target)
    cam.location = eye
    cam.rotation_euler = (target - eye).to_track_quat("-Z", "Y").to_euler()


def roblox(v):
    return (v[0], v[2], -v[1])


def write_layout(track, objects):
    lines = ["-- Written by TrackArt/track_build.py: don't edit, rebuild instead.", "return {"]
    lines.append("\tPack = %s," % (PACK_ID if PACK_ID else "nil"))
    lines.append("\tMeshRotation = { %d, %d, %d }," % MESH_ROTATION)
    lines.append("\tColors = {")
    for k, c in COLORS.items():
        lines.append("\t\t%s = { %d, %d, %d }," % (k, *c))
    lines.append("\t},")
    lines.append("\tMeshes = {")
    for o in objects:
        color = o.name[len("Track_"):]
        bb = [o.matrix_world @ Vector(b) for b in o.bound_box]
        lo = Vector((min(v.x for v in bb), min(v.y for v in bb), min(v.z for v in bb)))
        hi = Vector((max(v.x for v in bb), max(v.y for v in bb), max(v.z for v in bb)))
        c, s = (lo + hi) / 2, hi - lo
        mat, refl = MATERIALS.get(color, ("SmoothPlastic", 0))
        extra = (', Reflectance = %g' % refl) if refl else ""
        lines.append('\t\t{ Name = "%s", Color = "%s", Material = "%s", Center = { %.3f, %.3f, %.3f }, Size = { %.3f, %.3f, %.3f }%s },'
                     % (o.name, color, mat, *roblox(c), s.x, s.z, s.y, extra))
    lines.append("\t},")
    lx, ly, lz, lyaw = track.lobby
    rx, ry, rz = roblox((lx, ly, lz))
    lines.append("\t-- where players appear on foot (the paddock): x, y, z, yaw (degrees)")
    lines.append("\tLobby = { %.2f, %.2f, %.2f, %.1f }," % (rx, ry, rz, lyaw))
    lines.append("\t-- the grid, front first: x, y, z (the car's ground point), yaw (degrees)")
    lines.append("\tSpawns = {")
    for (x, y, z, yaw) in track.spawns:
        rx, ry, rz = roblox((x, y, z))
        lines.append("\t\t{ %.2f, %.2f, %.2f, %.1f }," % (rx, ry, rz, yaw))
    lines.append("\t},")
    lines.append("\t-- collision: x, y, z, size x, y, z, rotation x, y, z (degrees, YXZ), kind")
    lines.append("\tBoxes = {")
    for (c, ux, uy, uz, size, kind) in track.boxes:
        # the box's right, up and back in Roblox space: the columns of its rotation, which
        # CFrame.fromEulerAnglesYXZ(x, y, z) = Ry * Rx * Rz rebuilds from these angles
        R, U, B = Vector(roblox(ux)), Vector(roblox(uy)), Vector(roblox(uz))
        ax = math.degrees(math.asin(max(-1.0, min(1.0, -B.y))))
        ay = math.degrees(math.atan2(B.x, B.z))
        az = math.degrees(math.atan2(R.y, U.y))
        px, py, pz = roblox(c)
        lines.append('\t\t{ %.2f, %.2f, %.2f, %.2f, %.2f, %.2f, %.2f, %.2f, %.2f, "%s" },'
                     % (px, py, pz, size[0], size[1], size[2], ax, ay, az, kind))
    lines.append("\t},")
    lines.append("}")
    with open(LAYOUT, "w", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", LAYOUT, len(track.boxes), "boxes,", len(track.spawns), "spawns")


def build():
    scene, col = fresh_scene()
    track = Track()
    fr = build_road(track)
    xs = [f[0].x for f in fr]
    ys = [f[0].y for f in fr]
    fence = (min(xs) - FENCE_MARGIN, min(ys) - FENCE_MARGIN, max(xs) + FENCE_MARGIN, max(ys) + FENCE_MARGIN)
    build_grid(track)
    build_paddock(track)
    build_ground(track, fence)
    build_fence(track, fence)
    tire_walls(track)
    scatter(track, fence)
    objects = [s.make(col) for s in track.sheets.values() if s.faces]
    preview_stage(scene)
    for o in objects:
        print("mesh", o.name, len(o.data.polygons), "faces", tuple(round(d) for d in o.dimensions))
    build.track = track
    build.objects = objects
    write_layout(track, objects)
    return objects


def export(objects=None):
    objects = objects or build.objects
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    path = os.path.join(OUT, "TrackPack.fbx")
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH"}, global_scale=0.01, apply_unit_scale=True,
                             axis_forward="-Z", axis_up="Y", mesh_smooth_type="OFF", use_triangles=True,
                             bake_space_transform=True, path_mode="STRIP", add_leaf_bones=False)
    print("wrote", path, os.path.getsize(path))
    return path


if __name__ == "__main__":
    build()
    export()
