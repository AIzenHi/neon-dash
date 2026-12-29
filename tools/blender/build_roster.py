# Build the 5 new Neon Dash heroes (Mira / Blaze / Luna / Volt / Echo) in Blender.
# Run inside Blender:
#   blender --background --factory-startup --python build_roster.py -- <out_dir> [--only id,id]
# Front faces Blender -Y (=> glTF +Z). Feet bottom at z=0, origin bottom-center.
# Exports one GLB per hero, verifies the GLB and writes roster_report.json.
import sys, os, json, math, struct, traceback

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import bpy
from mathutils import Vector
from bl_common import (cleanup_all, make_mat, box, sphere, cyl, torus, capsule, prism_xz,
                       ribbon, chevron, select_only, auto_sharp, shade_smooth_all, set_mat,
                       apply_all_mods, stats_of, finalize_asset)

ARGV = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT_DIR = ARGV[0] if len(ARGV) > 0 else os.path.join(HERE, "out")
ONLY = None
for i, a in enumerate(ARGV):
    if a == "--only" and i + 1 < len(ARGV):
        ONLY = set(x.strip() for x in ARGV[i + 1].split(",") if x.strip())


# ------------------------------------------------------------------ helpers

def cone(name, loc, r1, r2, depth, mat, rot=(0, 0, 0), verts=10):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth,
                                    location=loc, rotation=rot)
    o = bpy.context.active_object
    o.name = name
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    shade_smooth_all(o)
    auto_sharp(o, 45)
    set_mat(o, mat)
    return o


def bar_between_xz(name, p, q, thick_x, thick_y, mat, y=0.0, bevel=0.006):
    """Rounded bar in the XZ plane from (x,z)=p to (x,z)=q, centered at y."""
    dx = q[0] - p[0]
    dz = q[1] - p[1]
    length = math.sqrt(dx * dx + dz * dz)
    cx = (p[0] + q[0]) * 0.5
    cz = (p[1] + q[1]) * 0.5
    ang = math.atan2(dx, dz)
    return box(name, (cx, y, cz), (thick_x, thick_y, length), mat, rot=(0, ang, 0),
               bevel=bevel, seg=2, sharp=None, weighted=False)


def arc_tube(name, center, radius, a0_deg, a1_deg, n, r, mat, seg=8, rings=4):
    pts = []
    for i in range(n + 1):
        a = math.radians(a0_deg + (a1_deg - a0_deg) * i / float(n))
        pts.append((center[0] + math.cos(a) * radius, center[1], center[2] + math.sin(a) * radius))
    for i in range(n):
        capsule("%s_%d" % (name, i), pts[i], pts[i + 1], r, mat, seg=seg, rings=rings)
    return pts


def star_pts(cx, cz, r_out, r_in, points=5, rot_deg=90.0):
    pts = []
    for i in range(points * 2):
        a = math.radians(rot_deg) + math.pi * i / float(points)
        r = r_out if i % 2 == 0 else r_in
        pts.append((cx + math.cos(a) * r, cz + math.sin(a) * r))
    return pts


def crescent_pts(cx, cz, R, r, off_x, n=10):
    # intersection angles computed for R, r, offset
    ix = (R * R - r * r + off_x * off_x) / (2.0 * off_x)
    iz = math.sqrt(max(0.0, R * R - ix * ix))
    a_out = math.degrees(math.atan2(iz, ix))
    a_in = math.degrees(math.atan2(iz, ix - off_x))
    pts = []
    for i in range(n + 1):  # outer arc through the left side
        a = math.radians(a_out + (360.0 - 2.0 * a_out) * i / float(n))
        pts.append((cx + R * math.cos(a), cz + R * math.sin(a)))
    for i in range(n + 1):  # inner arc back
        a = math.radians((360.0 - a_in) - (360.0 - 2.0 * a_in) * i / float(n))
        pts.append((cx + off_x + r * math.cos(a), cz + r * math.sin(a)))
    return pts


def palette(prefix, main, main_glow, accent, accent_glow,
            white=(0.78, 0.80, 0.85), grey=(0.36, 0.39, 0.44), dark=(0.030, 0.036, 0.050),
            glow_strength=3.0, accent_strength=2.5):
    return {
        "white": make_mat(prefix + "White", white, metallic=0.15, roughness=0.32, coat=0.3),
        "grey": make_mat(prefix + "Grey", grey, metallic=0.25, roughness=0.35, coat=0.15),
        "dark": make_mat(prefix + "Dark", dark, metallic=0.45, roughness=0.28),
        "visor": make_mat(prefix + "Visor", (0.006, 0.010, 0.022), metallic=0.55, roughness=0.08, coat=0.6),
        "main": make_mat(prefix + "Main", main, metallic=0.12, roughness=0.34, coat=0.25),
        "glow": make_mat(prefix + "Glow", tuple(c * 0.72 for c in main_glow), metallic=0.0, roughness=0.22,
                         emission=main_glow, emission_strength=glow_strength),
        "accent": make_mat(prefix + "Accent", accent, metallic=0.10, roughness=0.35, coat=0.2),
        "accent_glow": make_mat(prefix + "AccentGlow", tuple(c * 0.72 for c in accent_glow), metallic=0.0,
                                roughness=0.25, emission=accent_glow, emission_strength=accent_strength),
        "spark": make_mat(prefix + "Spark", (1.0, 1.0, 1.0), metallic=0.0, roughness=0.1,
                          emission=(0.85, 1.0, 1.0), emission_strength=2.5),
    }


def chibi_core(P, *, upper=0.0, torso=(0.36, 0.26, 0.34), head=(0.225, 0.20, 0.185), head_y=0.005,
               leg_x=0.105, visor_scale=1.0, ear_pods=True, boot=1.0, leg_r=1.0, arm_r=1.0,
               shoe_glow=True, shoulder=True, shoulder_mat=None, sole_mat=None,
               chest_plate_mat=None, belly_mat=None, eye_scale=1.0, smile_w=1.0, extra=None):
    tw, td, th = torso
    hx, hy, hz = head
    torso_z = 0.635 + upper
    pelvis_z = 0.43 + upper
    head_z = 0.985 + upper
    neck_z = 0.80 + upper
    leg_top = 0.415 + upper
    knee_z = 0.265 + upper * 0.5
    ankle_z = 0.125 + upper * 0.3
    chest_z = torso_z + 0.065
    front = -td * 0.5
    smat = shoulder_mat or P["main"]
    solmat = sole_mat or P["main"]
    cplmat = chest_plate_mat or P["grey"]
    bmat = belly_mat or P["main"]

    # torso
    box("Torso", (0, 0, torso_z), torso, P["white"], bevel=0.085, seg=4, sharp=None, weighted=False)
    box("BellyBand", (0, front - 0.02, torso_z - th * 0.40), (tw * 0.62, 0.075, 0.055), bmat,
        bevel=0.02, seg=2, sharp=None, weighted=False)
    box("ChestPlate", (0, front + 0.008, chest_z), (tw * 0.71, 0.07, 0.17), cplmat,
        bevel=0.035, seg=3, sharp=None, weighted=False)
    sphere("ChestCore", (0, front - 0.030, chest_z), (0.048, 0.022, 0.048), P["glow"], seg=16, rings=8)
    torus("ChestRing", (0, front - 0.028, chest_z), 0.066, 0.013, P["dark"], rot=(math.pi / 2, 0, 0),
          maj_seg=16, min_seg=6)
    cyl("Neck", (0, 0, neck_z), max(0.07, hx * 0.37), 0.085, P["dark"], verts=18, bevel=0.012, seg=2)

    # head
    sphere("Head", (0, head_y, head_z), head, P["white"], seg=30, rings=15)
    box("VisorBezel", (0, head_y - hy * 0.66, head_z), (hx * 1.64 * visor_scale, 0.10, hz * 1.16),
        P["grey"], bevel=0.065, seg=4, sharp=None, weighted=False)
    box("Visor", (0, head_y - hy * 0.78, head_z), (hx * 1.51 * visor_scale, 0.115, hz * 1.0),
        P["visor"], bevel=0.06, seg=5, sharp=None, weighted=False)
    eye_y = head_y - hy - 0.009
    for s in (-1, 1):
        sphere("Eye", (s * hx * 0.35, eye_y, head_z + 0.013),
               (hx * 0.183 * eye_scale, 0.022, hx * 0.221 * eye_scale), P["glow"], seg=18, rings=9)
        sphere("EyeSpark", (s * hx * 0.35 - 0.012, eye_y - 0.019, head_z + 0.029),
               (0.012, 0.009, 0.015), P["spark"], seg=10, rings=5)
        sphere("Cheek", (s * hx * 0.545, head_y - hy - 0.003, head_z - 0.057),
               (0.016, 0.012, 0.016), P["accent_glow"], seg=10, rings=5)
    box("Smile", (0, eye_y - 0.005, head_z - 0.060), (hx * 0.32 * smile_w, 0.02, 0.016), P["glow"],
        bevel=0.008, seg=2, sharp=None, weighted=False)

    if ear_pods:
        for s in (-1, 1):
            cyl("EarPod", (s * (hx - 0.01), head_y, head_z - hz * 0.05), hx * 0.33, 0.065, P["grey"],
                rot=(0, math.pi / 2, 0), verts=20, bevel=0.016, seg=2)
            cyl("EarDisc", (s * (hx + 0.027), head_y, head_z - hz * 0.05), hx * 0.221, 0.028, P["main"],
                rot=(0, math.pi / 2, 0), verts=16, bevel=0.008, seg=2)
            sphere("EarGlow", (s * (hx + 0.042), head_y, head_z - hz * 0.05), (0.012, 0.026, 0.026),
                   P["glow"], seg=12, rings=6)

    # arms
    for s in (-1, 1):
        if shoulder:
            sphere("ShoulderPad", (s * (tw * 0.5 + 0.045), 0.0, torso_z + 0.10), (0.085, 0.09, 0.085),
                   smat, seg=18, rings=9)
        ax = tw * 0.5
        capsule("UpperArm", (s * (ax + 0.07), 0.0, torso_z + 0.065),
                (s * (ax + 0.155), -0.015, torso_z - 0.07), 0.052 * arm_r, P["white"], seg=12, rings=5)
        sphere("Elbow", (s * (ax + 0.155), -0.015, torso_z - 0.07), (0.058 * arm_r,) * 3, P["dark"],
               seg=14, rings=7)
        capsule("Forearm", (s * (ax + 0.155), -0.015, torso_z - 0.07),
                (s * (ax + 0.195), -0.115, torso_z - 0.215), 0.055 * arm_r, P["grey"], seg=12, rings=5)
        d = Vector((s * 0.035, -0.095, -0.108))
        trot = d.to_track_quat("Z", "Y").to_euler()
        torus("Cuff", (s * (ax + 0.198), -0.12, torso_z - 0.22), 0.056 * arm_r, 0.018, P["main"],
              rot=trot, maj_seg=12, min_seg=6)
        sphere("Hand", (s * (ax + 0.21), -0.155, torso_z - 0.25),
               (0.065 * arm_r, 0.076 * arm_r, 0.062 * arm_r), P["white"], seg=14, rings=7)
        sphere("Thumb", (s * (ax + 0.158), -0.165, torso_z - 0.235),
               (0.028 * arm_r, 0.036 * arm_r, 0.028 * arm_r), P["white"], seg=10, rings=5)

    # hips & legs
    box("Pelvis", (0, 0, pelvis_z), (tw * 0.75, 0.21, 0.13), P["dark"], bevel=0.05, seg=3,
        sharp=None, weighted=False)
    box("WaistBand", (0, 0, pelvis_z + 0.032), (tw * 0.83, 0.235, 0.034), P["main"], bevel=0.015,
        seg=2, sharp=None, weighted=False)
    for s in (-1, 1):
        capsule("Thigh", (s * leg_x, 0.0, leg_top), (s * (leg_x + 0.015), -0.02, knee_z),
                0.068 * leg_r, P["white"], seg=14, rings=5)
        sphere("KneePad", (s * (leg_x + 0.015), -0.058, knee_z), (0.056, 0.05, 0.062), P["main"],
               seg=14, rings=7)
        capsule("Shin", (s * (leg_x + 0.015), -0.02, knee_z), (s * (leg_x + 0.02), 0.0, ankle_z),
                0.058 * leg_r, P["grey"], seg=12, rings=5)
        torus("AnkleCuff", (s * (leg_x + 0.02), 0.0, ankle_z), 0.054, 0.016, P["main"], maj_seg=12, min_seg=6)
        sx = s * (leg_x + 0.02)
        box("Shoe", (sx, -0.04, 0.078 * boot), (0.155 * boot, 0.27 * boot, 0.115 * boot), P["white"],
            bevel=0.05, seg=4, sharp=None, weighted=False)
        box("ToeCap", (sx, -0.15 * boot, 0.072 * boot), (0.142 * boot, 0.11 * boot, 0.078 * boot),
            P["grey"], bevel=0.035, seg=3, sharp=None, weighted=False)
        box("Sole", (sx, -0.045 * boot, 0.028 * boot), (0.17 * boot, 0.30 * boot, 0.056 * boot),
            solmat, bevel=0.024, seg=3, sharp=None, weighted=False)
        box("ShoeTongue", (sx, -0.055 * boot, 0.132 * boot), (0.06 * boot, 0.07 * boot, 0.024 * boot),
            P["main"], bevel=0.01, seg=2, sharp=None, weighted=False)
        if shoe_glow:
            box("ShoeGlow", (sx + s * (0.085 * boot + 0.002), -0.03 * boot, 0.078 * boot),
                (0.014, 0.105 * boot, 0.026 * boot), P["glow"], bevel=0.006, seg=2, sharp=None, weighted=False)

    return {
        "upper": upper, "torso_z": torso_z, "pelvis_z": pelvis_z, "head_z": head_z, "neck_z": neck_z,
        "knee_z": knee_z, "ankle_z": ankle_z, "chest_z": chest_z, "tw": tw, "td": td, "th": th,
        "hx": hx, "hy": hy, "hz": hz, "head_y": head_y, "leg_x": leg_x, "front": front,
        "eye_y": eye_y, "head_top": head_z + hz, "head_front": head_y - hy,
        "hand_x": tw * 0.5 + 0.21, "hand_z": torso_z - 0.25,
        "shoe_x": leg_x + 0.02, "shoe_y": -0.04, "shoe_z": 0.078 * boot, "boot": boot,
    }


# ------------------------------------------------------------------ heroes

def build_mira():
    P = palette("Mira", main=(0.02, 0.52, 0.46), main_glow=(0.10, 1.00, 0.85),
                accent=(0.66, 1.00, 0.93), accent_glow=(0.55, 1.00, 0.92), glow_strength=3.0)
    C = chibi_core(P, upper=0.045, torso=(0.31, 0.22, 0.32), head=(0.215, 0.195, 0.18),
                   leg_x=0.098, visor_scale=1.06, boot=0.95, leg_r=0.95, arm_r=0.92,
                   shoulder_mat=P["white"], sole_mat=P["main"])
    hx, hy, hz, hz_c, hy_c = C["hx"], C["hy"], C["hz"], C["head_z"], C["head_y"]
    zc = hz_c - hz * 0.05

    # --- cat-ear headphones: over-head band + two triangular ears
    arc_tube("CatBand", (0, hy_c + 0.01, hz_c + 0.015), hx + 0.035, 14.0, 166.0, 7, 0.03, P["dark"],
             seg=10, rings=5)
    arc_tube("CatBandTrim", (0, hy_c - 0.02, hz_c + 0.015), hx + 0.035, 26.0, 154.0, 6, 0.014,
             P["glow"], seg=8, rings=4)
    ear_base_z = C["head_top"] + 0.022
    for s in (-1, 1):
        bx = s * 0.135
        pts_outer = [(bx - 0.075, ear_base_z), (bx + 0.075, ear_base_z), (bx + s * 0.025, ear_base_z + 0.155)]
        prism_xz("CatEar", pts_outer, hy_c - 0.02, hy_c + 0.09, P["main"], bevel=0.014)
        pts_inner = [(bx - 0.036, ear_base_z + 0.022), (bx + 0.036, ear_base_z + 0.022),
                     (bx + s * 0.015, ear_base_z + 0.105)]
        prism_xz("CatEarInner", pts_inner, hy_c - 0.034, hy_c - 0.012, P["glow"], bevel=0.005)

        # ear cup shell + glowing ring
        cyl("EarCup", (s * (hx + 0.012), hy_c, zc), hx * 0.43, 0.075, P["white"],
            rot=(0, math.pi / 2, 0), verts=22, bevel=0.02, seg=2)
        torus("EarCupRing", (s * (hx + 0.052), hy_c, zc), hx * 0.30, 0.015, P["glow"],
              rot=(0, math.pi / 2, 0), maj_seg=18, min_seg=6)
        sphere("EarCupDot", (s * (hx + 0.056), hy_c, zc), (0.014, 0.028, 0.028), P["spark"],
               seg=10, rings=5)

        # wing-shaped ear fins sweeping back/out
        w1 = [(s * (hx + 0.02), zc + 0.03), (s * (hx + 0.23), zc + 0.165),
              (s * (hx + 0.20), zc + 0.055), (s * (hx + 0.04), zc - 0.035)]
        prism_xz("WingFin", w1, hy_c + 0.015, hy_c + 0.05, P["white"], bevel=0.01)
        w2 = [(s * (hx + 0.035), zc - 0.015), (s * (hx + 0.195), zc - 0.02),
              (s * (hx + 0.13), zc - 0.105), (s * (hx + 0.025), zc - 0.08)]
        prism_xz("WingFinGlow", w2, hy_c + 0.02, hy_c + 0.045, P["glow"], bevel=0.007)
        w3 = [(s * (hx + 0.04), zc + 0.085), (s * (hx + 0.185), zc + 0.235),
              (s * (hx + 0.16), zc + 0.155), (s * (hx + 0.04), zc + 0.04)]
        prism_xz("WingFinTop", w3, hy_c + 0.02, hy_c + 0.048, P["main"], bevel=0.008)

        # whisker marks on the visor edge
        for k in (-1, 0, 1):
            box("Whisker", (s * (hx * 0.75 + abs(k) * 0.0), C["eye_y"] - 0.004, zc - 0.045 + k * 0.022),
                (0.045, 0.010, 0.009), P["glow"], bevel=0.004, seg=2, sharp=None, weighted=False)

    # --- cat tail sweeping up behind
    tail_pts = [(0.03, 0.13, C["pelvis_z"] + 0.04), (0.13, 0.29, C["pelvis_z"] + 0.10),
                (0.24, 0.40, C["pelvis_z"] + 0.26), (0.285, 0.39, C["pelvis_z"] + 0.45),
                (0.23, 0.34, C["pelvis_z"] + 0.59)]
    ribbon("CatTail", tail_pts, [0.07, 0.078, 0.072, 0.056, 0.03], P["main"], thickness=0.03, sub=5)
    sphere("TailTip", tail_pts[-1], (0.036, 0.036, 0.036), P["glow"], seg=12, rings=6)

    # --- slim mint scarf
    nz = C["neck_z"]
    torus("ScarfWrap", (0, 0, nz), hx * 0.68, 0.042, P["main"], scale=(1.05, 0.95, 0.9), maj_seg=24, min_seg=8)
    sphere("ScarfKnot", (-0.13, 0.07, nz - 0.01), (0.05, 0.045, 0.045), P["main"], seg=14, rings=7)
    ribbon("ScarfTail", [(-0.14, 0.08, nz), (-0.25, 0.20, nz + 0.02), (-0.35, 0.32, nz - 0.06),
                         (-0.42, 0.42, nz - 0.20)],
           [0.085, 0.11, 0.09, 0.045], P["main"], thickness=0.014, sub=5)
    ribbon("ScarfTail2", [(-0.14, 0.09, nz - 0.01), (-0.22, 0.21, nz - 0.04), (-0.29, 0.31, nz - 0.13)],
           [0.065, 0.08, 0.04], P["glow"], thickness=0.01, sub=4)

    # --- chest V + belt gem
    chevron("ChestV", (0, C["front"] - 0.048, C["chest_z"]), 0.17, 0.065, 0.024, 0.02, P["glow"], point_up=False)
    sphere("BeltGem", (0, C["front"] - 0.028, C["pelvis_z"] + 0.032), (0.032, 0.02, 0.032), P["glow"],
           seg=12, rings=6)


def build_blaze():
    P = palette("Blaze", main=(0.62, 0.035, 0.02), main_glow=(1.00, 0.14, 0.04),
                accent=(1.00, 0.36, 0.02), accent_glow=(1.00, 0.46, 0.05),
                white=(0.150, 0.150, 0.165), grey=(0.33, 0.33, 0.36), dark=(0.025, 0.025, 0.03),
                glow_strength=3.2)
    C = chibi_core(P, upper=-0.01, torso=(0.42, 0.28, 0.36), head=(0.235, 0.205, 0.19),
                   leg_x=0.125, boot=1.12, visor_scale=1.02, shoulder_mat=P["main"],
                   sole_mat=P["accent"], eye_scale=0.92)
    hx, hy, hz, hz_c, hy_c = C["hx"], C["hy"], C["hz"], C["head_z"], C["head_y"]
    zc = hz_c - hz * 0.05
    ztop = C["head_top"]

    # --- flame crown: 5 leaning flame cones with glowing cores
    cone("FlameCenter", (0, 0.035, ztop + 0.085), 0.075, 0.006, 0.30, P["main"], rot=(-0.42, 0, 0), verts=10)
    cone("FlameCenterCore", (0, 0.005, ztop + 0.075), 0.042, 0.004, 0.20, P["accent_glow"],
         rot=(-0.40, 0, 0), verts=8)
    for s in (-1, 1):
        cone("FlameSide", (s * 0.085, 0.055, ztop + 0.065), 0.058, 0.005, 0.23, P["accent"],
             rot=(-0.55, 0, -s * 0.18), verts=10)
        cone("FlameSideCore", (s * 0.082, 0.03, ztop + 0.055), 0.032, 0.004, 0.15, P["accent_glow"],
             rot=(-0.52, 0, -s * 0.18), verts=8)
        cone("FlameOuter", (s * 0.16, 0.07, ztop + 0.025), 0.042, 0.004, 0.16, P["main"],
             rot=(-0.72, 0, -s * 0.36), verts=8)
    # forehead flame crest
    chevron("FlameCrest", (0, C["head_front"] + 0.008, hz_c + hz * 0.72), 0.15, 0.055, 0.024, 0.02,
            P["accent_glow"], point_up=True)
    # ear vents
    for s in (-1, 1):
        cyl("EarVent", (s * (hx + 0.03), hy_c, zc), hx * 0.30, 0.05, P["main"], rot=(0, math.pi / 2, 0),
            verts=18, bevel=0.012, seg=2)
        torus("EarVentRing", (s * (hx + 0.058), hy_c, zc), hx * 0.20, 0.012, P["accent_glow"],
              rot=(0, math.pi / 2, 0), maj_seg=14, min_seg=6)
        # angular shoulder pauldrons + spikes
        px = s * (C["tw"] * 0.5 + 0.04)
        box("Pauldron", (px, 0.0, C["torso_z"] + 0.125), (0.17, 0.19, 0.115), P["main"],
            rot=(0, 0, -s * 0.12), bevel=0.035, seg=3, sharp=None, weighted=False)
        box("PauldronGlow", (px + s * 0.055, -0.075, C["torso_z"] + 0.125), (0.05, 0.02, 0.07),
            P["accent_glow"], bevel=0.008, seg=2, sharp=None, weighted=False)
        cone("PauldronSpike", (px + s * 0.115, 0.0, C["torso_z"] + 0.155), 0.048, 0.004, 0.15,
             P["accent_glow"], rot=(0, s * math.pi / 2, 0), verts=8)
        # fierce slanted brow
        box("Brow", (s * hx * 0.36, C["eye_y"] - 0.006, hz_c + 0.052), (hx * 0.40, 0.022, 0.03),
            P["accent_glow"], rot=(0, -s * 0.34, 0), bevel=0.008, seg=2, sharp=None, weighted=False)

    # --- turbine backpack
    box("TurbinePack", (0, 0.22, C["torso_z"] + 0.045), (0.36, 0.20, 0.34), P["dark"], bevel=0.07,
        seg=4, sharp=None, weighted=False)
    box("PackRidge", (0, 0.225, C["torso_z"] + 0.225), (0.28, 0.16, 0.06), P["main"], bevel=0.025,
        seg=3, sharp=None, weighted=False)
    for s in (-1, 1):
        tx = s * 0.115
        ty = 0.35
        tz = C["torso_z"] + 0.055
        cyl("Turbine", (tx, ty, tz), 0.105, 0.13, P["dark"], rot=(math.pi / 2, 0, 0), verts=20,
            bevel=0.02, seg=2)
        torus("TurbineRim", (tx, ty + 0.068, tz), 0.098, 0.022, P["accent_glow"], rot=(math.pi / 2, 0, 0),
              maj_seg=20, min_seg=7)
        sphere("TurbineHub", (tx, ty + 0.078, tz), (0.05, 0.03, 0.05), P["glow"], seg=14, rings=7)
        for k in range(3):
            ang = k * math.pi / 3.0
            box("TurbineBlade", (tx, ty + 0.068, tz), (0.155, 0.016, 0.032), P["accent"],
                rot=(0, ang, 0), bevel=0.006, seg=2, sharp=None, weighted=False)
        # exhaust pipes + flames
        cyl("Exhaust", (s * 0.115, 0.30, C["torso_z"] - 0.17), 0.055, 0.16, P["dark"],
            rot=(math.radians(35), 0, 0), verts=16, bevel=0.012, seg=2)
        torus("ExhaustRim", (s * 0.115, 0.346, C["torso_z"] - 0.235), 0.057, 0.014, P["accent_glow"],
              rot=(math.radians(35), 0, 0), maj_seg=14, min_seg=6)
        cone("ExhaustFlame", (s * 0.115, 0.385, C["torso_z"] - 0.30), 0.045, 0.004, 0.15,
             P["accent_glow"], rot=(-2.6, 0, 0), verts=8)
        # red shin guards + glow stripe
        sx = s * (C["leg_x"] + 0.02)
        box("ShinGuard", (sx, -0.055, C["knee_z"] - 0.075), (0.135, 0.10, 0.19), P["main"],
            bevel=0.032, seg=3, sharp=None, weighted=False)
        box("ShinGlow", (sx, -0.108, C["knee_z"] - 0.085), (0.045, 0.02, 0.13), P["accent_glow"],
            bevel=0.008, seg=2, sharp=None, weighted=False)
        # chest side glow strips
        box("ChestStripe", (s * C["tw"] * 0.27, C["front"] - 0.04, C["chest_z"]),
            (0.03, 0.02, 0.155), P["accent_glow"], bevel=0.008, seg=2, sharp=None, weighted=False)
        # twin exhaust streamers
        ribbon("Streamer", [(s * 0.12, 0.24, C["torso_z"] + 0.18), (s * 0.20, 0.40, C["torso_z"] + 0.21),
                            (s * 0.27, 0.56, C["torso_z"] + 0.14), (s * 0.30, 0.64, C["torso_z"] + 0.02)],
               [0.07, 0.09, 0.075, 0.04], P["main"], thickness=0.012, sub=4)

    # angry orange mouth slit
    box("Grin", (0, C["eye_y"] - 0.003, hz_c - 0.062), (hx * 0.30, 0.022, 0.02), P["accent_glow"],
        bevel=0.007, seg=2, sharp=None, weighted=False)


def build_luna():
    P = palette("Luna", main=(0.30, 0.10, 0.62), main_glow=(0.66, 0.36, 1.00),
                accent=(0.72, 0.60, 0.96), accent_glow=(1.00, 0.86, 0.42), glow_strength=3.0)
    C = chibi_core(P, upper=0.03, torso=(0.32, 0.22, 0.32), head=(0.225, 0.20, 0.185),
                   leg_x=0.098, visor_scale=1.0, boot=0.95, leg_r=0.95,
                   shoulder_mat=P["accent"], sole_mat=P["main"], chest_plate_mat=P["accent"],
                   belly_mat=P["accent"])
    hx, hy, hz, hz_c, hy_c = C["hx"], C["hy"], C["hz"], C["head_z"], C["head_y"]
    zc = hz_c - hz * 0.05
    front = C["head_front"]

    # --- crescent moon crest on the forehead
    crest = crescent_pts(0.0, hz_c + hz * 0.60, 0.092, 0.078, 0.040, n=10)
    prism_xz("MoonCrest", crest, front - 0.040, front - 0.004, P["accent_glow"], bevel=0.006)
    crest2 = crescent_pts(0.0, hz_c + hz * 0.60, 0.062, 0.052, 0.027, n=8)
    prism_xz("MoonCrestIn", crest2, front - 0.050, front - 0.038, P["glow"], bevel=0.004)
    # tiara band over the temple
    arc_tube("Tiara", (0, hy_c + 0.005, hz_c + 0.01), hx + 0.018, 20.0, 160.0, 4, 0.014,
             P["accent_glow"], seg=6, rings=3)

    for s in (-1, 1):
        # star hairpins hanging by the ears
        star = star_pts(s * (hx + 0.055), zc - 0.135, 0.062, 0.028, 5, 90.0)
        prism_xz("StarPin", star, hy_c - 0.03, hy_c + 0.012, P["accent_glow"], bevel=0.005)
        # crescent ear discs
        torus("EarRing", (s * (hx + 0.045), hy_c, zc), hx * 0.27, 0.014, P["accent_glow"],
              rot=(0, math.pi / 2, 0), maj_seg=16, min_seg=6)
        # shoulder stars
        star2 = star_pts(s * (C["tw"] * 0.5 + 0.045), C["torso_z"] + 0.10 + 0.055, 0.04, 0.018, 5, 90.0)
        prism_xz("ShoulderStar", star2, -0.07, -0.035, P["accent_glow"], bevel=0.004)

    # --- starry cape flowing down the back
    cape_pts = [(0, 0.14, C["head_z"] - 0.14), (0, 0.27, C["torso_z"] + 0.06),
                (0, 0.35, C["pelvis_z"] - 0.04), (0, 0.38, C["pelvis_z"] - 0.24),
                (0, 0.37, C["pelvis_z"] - 0.36)]
    ribbon("Cape", cape_pts, [0.30, 0.39, 0.44, 0.40, 0.30], P["main"], thickness=0.022, sub=5)
    ribbon("CapeLining", [(p[0], p[1] - 0.018, p[2]) for p in cape_pts],
           [0.23, 0.31, 0.36, 0.32, 0.23], P["accent"], thickness=0.012, sub=5)
    for i, (cx, cz, rr) in enumerate([(0.0, C["torso_z"] + 0.02, 0.062), (-0.12, C["pelvis_z"] - 0.06, 0.04),
                                      (0.13, C["pelvis_z"] - 0.12, 0.045), (0.0, C["pelvis_z"] - 0.30, 0.035)]):
        star3 = star_pts(cx, cz, rr, rr * 0.45, 5, 90.0)
        prism_xz("CapeStar%d" % i, star3, 0.395, 0.412, P["accent_glow"], bevel=0.004)

    # --- layered skirt
    cone("Skirt", (0, 0, C["pelvis_z"] + 0.005), 0.24, 0.16, 0.135, P["accent"], verts=20)
    torus("SkirtTrim", (0, 0, C["pelvis_z"] - 0.058), 0.236, 0.014, P["glow"], maj_seg=20, min_seg=5)
    torus("SkirtTrim2", (0, 0, C["pelvis_z"] - 0.02), 0.212, 0.010, P["accent_glow"], maj_seg=18, min_seg=4)

    # --- collar & chest star
    torus("Collar", (0, 0, C["neck_z"]), hx * 0.64, 0.036, P["accent"], scale=(1.05, 0.95, 0.9),
          maj_seg=24, min_seg=8)
    star_c = star_pts(0.0, C["chest_z"] + 0.015, 0.068, 0.030, 5, 90.0)
    prism_xz("ChestStar", star_c, C["front"] - 0.062, C["front"] - 0.040, P["accent_glow"], bevel=0.005)

    # --- floating moon orb beside shoulder
    orb = (0.47, 0.10, hz_c + 0.05)
    sphere("MoonOrb", orb, (0.072, 0.072, 0.072), P["glow"], seg=16, rings=8)
    torus("MoonOrbRing", orb, 0.108, 0.011, P["accent_glow"], rot=(0.55, 0.25, 0.2), maj_seg=18, min_seg=4)
    star_o = star_pts(orb[0] + 0.17, orb[2] + 0.11, 0.036, 0.016, 5, 90.0)
    prism_xz("MoonOrbStar", star_o, orb[1] - 0.012, orb[1] + 0.012, P["accent_glow"], bevel=0.003)

    # --- boot stars
    for s in (-1, 1):
        star_b = star_pts(s * C["shoe_x"], C["shoe_z"] - 0.005, 0.034, 0.015, 5, 90.0)
        prism_xz("BootStar", star_b, -0.26, -0.244, P["accent_glow"], bevel=0.003)


def build_volt():
    P = palette("Volt", main=(0.95, 0.70, 0.03), main_glow=(0.20, 0.56, 1.00),
                accent=(0.06, 0.28, 0.85), accent_glow=(1.00, 0.86, 0.14), glow_strength=3.2)
    C = chibi_core(P, upper=-0.045, torso=(0.40, 0.29, 0.34), head=(0.255, 0.22, 0.20),
                   leg_x=0.12, boot=1.16, visor_scale=1.02, shoulder_mat=P["main"],
                   sole_mat=P["accent"], arm_r=1.06, leg_r=1.05, eye_scale=0.95)
    hx, hy, hz, hz_c, hy_c = C["hx"], C["hy"], C["hz"], C["head_z"], C["head_y"]
    zc = hz_c - hz * 0.05
    ztop = C["head_top"]

    # --- lightning bolt antennas
    for s in (-1, 1):
        socket = (s * 0.095, hy_c, ztop - 0.012)
        sphere("BoltSocket", socket, (0.055, 0.055, 0.042), P["dark"], seg=14, rings=7)
        pts = [(s * 0.095, ztop - 0.005), (s * 0.175, ztop + 0.070), (s * 0.105, ztop + 0.085),
               (s * 0.165, ztop + 0.185)]
        for k in range(3):
            bar_between_xz("BoltAnt%d" % k, pts[k], pts[k + 1], 0.052, 0.038, P["accent_glow"],
                           y=hy_c - 0.005, bevel=0.009)
        # blue inner bolt overlay for depth
        pts2 = [(s * 0.102, ztop + 0.012), (s * 0.158, ztop + 0.066), (s * 0.10, ztop + 0.083),
                (s * 0.150, ztop + 0.166)]
        for k in range(3):
            bar_between_xz("BoltCore%d" % k, pts2[k], pts2[k + 1], 0.020, 0.014, P["glow"],
                           y=hy_c - 0.032, bevel=0.004)
        # small forehead bolt emblem
        # ear coils: yellow shell + blue glow ring
        cyl("EarCoil", (s * (hx + 0.02), hy_c, zc), hx * 0.30, 0.08, P["main"], rot=(0, math.pi / 2, 0),
            verts=14, bevel=0.016, seg=2)
        torus("EarCoilRing", (s * (hx + 0.065), hy_c, zc), hx * 0.20, 0.016, P["glow"],
              rot=(0, math.pi / 2, 0), maj_seg=12, min_seg=5)
        sphere("EarCoilDot", (s * (hx + 0.070), hy_c, zc), (0.014, 0.026, 0.026), P["spark"],
               seg=10, rings=5)
        # blue gauntlets over the hands
        hs = s * C["hand_x"]
        sphere("Gauntlet", (hs, -0.155, C["hand_z"]), (0.082, 0.088, 0.08), P["accent"], seg=14, rings=7)
        torus("GauntletCuff", (s * (C["tw"] * 0.5 + 0.19), -0.12, C["torso_z"] - 0.215), 0.062, 0.02,
              P["main"], rot=(math.radians(45), 0, 0), maj_seg=14, min_seg=6)
        # shin guards blue with yellow stripes
        sx = s * (C["leg_x"] + 0.02)
        box("ShinPlate", (sx, -0.06, C["knee_z"] - 0.075), (0.14, 0.105, 0.18), P["accent"],
            bevel=0.035, seg=2, sharp=None, weighted=False)
        box("ShinStripe", (sx, -0.117, C["knee_z"] - 0.08), (0.05, 0.02, 0.12), P["accent_glow"],
            bevel=0.008, seg=2, sharp=None, weighted=False)
        # toe guards
        box("ToeGuard", (sx, -0.19, 0.095), (0.165, 0.09, 0.07), P["main"], bevel=0.025, seg=2,
            sharp=None, weighted=False)

    # chest bolt emblem (upper chest)
    chevron("ChestBoltA", (0, C["front"] - 0.05, C["chest_z"] + 0.075), 0.11, 0.05, 0.022, 0.02,
            P["accent_glow"], point_up=True)

    # --- battery backpack
    bz = C["torso_z"] + 0.015
    box("Battery", (0, 0.205, bz), (0.27, 0.17, 0.30), P["accent"], bevel=0.05, seg=4,
        sharp=None, weighted=False)
    box("BatteryTop", (0, 0.205, bz + 0.16), (0.22, 0.14, 0.055), P["main"], bevel=0.02, seg=3,
        sharp=None, weighted=False)
    box("BatteryBottom", (0, 0.205, bz - 0.16), (0.22, 0.14, 0.05), P["dark"], bevel=0.02, seg=3,
        sharp=None, weighted=False)
    cyl("BatteryNub", (0.06, 0.205, bz + 0.205), 0.035, 0.055, P["main"], verts=12, bevel=0.01, seg=2)
    box("BatteryNub2", (-0.06, 0.205, bz + 0.20), (0.07, 0.07, 0.035), P["main"], bevel=0.012, seg=2,
        sharp=None, weighted=False)
    for k in range(4):
        box("ChargeBar%d" % k, (0, 0.294, bz - 0.085 + k * 0.056), (0.155, 0.018, 0.032),
            P["accent_glow"], bevel=0.008, seg=2, sharp=None, weighted=False)
    # plus / minus terminals
    box("PlusH", (0.078, 0.296, bz + 0.115), (0.036, 0.012, 0.012), P["white"], bevel=0.004, seg=2,
        sharp=None, weighted=False)
    box("PlusV", (0.078, 0.296, bz + 0.115), (0.012, 0.012, 0.036), P["white"], bevel=0.004, seg=2,
        sharp=None, weighted=False)
    box("Minus", (-0.078, 0.296, bz + 0.115), (0.036, 0.012, 0.012), P["white"], bevel=0.004, seg=2,
        sharp=None, weighted=False)
    # cables battery -> shoulders
    for s in (-1, 1):
        capsule("Cable", (s * 0.13, 0.24, bz + 0.10), (s * (C["tw"] * 0.5 + 0.01), 0.10, C["torso_z"] + 0.15),
                0.016, P["dark"], seg=8, rings=4)
        # shoulder blue stripe
        box("ShoulderStripe", (s * (C["tw"] * 0.5 + 0.045), -0.06, C["torso_z"] + 0.14),
            (0.07, 0.03, 0.03), P["accent_glow"], bevel=0.008, seg=2, sharp=None, weighted=False)


def build_echo():
    P = palette("Echo", main=(0.05, 0.52, 0.30), main_glow=(0.16, 1.00, 0.52),
                accent=(0.72, 1.00, 0.86), accent_glow=(0.50, 1.00, 0.78), glow_strength=3.0)
    C = chibi_core(P, upper=0.0, torso=(0.36, 0.26, 0.34), head=(0.24, 0.21, 0.19),
                   leg_x=0.11, boot=1.05, visor_scale=1.0, shoulder=False, sole_mat=P["main"],
                   eye_scale=1.06)
    hx, hy, hz, hz_c, hy_c = C["hx"], C["hy"], C["hz"], C["head_z"], C["head_y"]
    zc = hz_c - hz * 0.05
    ztop = C["head_top"]

    # --- round bear/mouse ears with glowing inner discs
    for s in (-1, 1):
        ex = s * 0.195
        ez = ztop - 0.015
        sphere("RoundEar", (ex, hy_c, ez), (0.092, 0.075, 0.092), P["white"], seg=18, rings=9)
        sphere("RoundEarRing", (ex, hy_c - 0.062, ez), (0.060, 0.025, 0.060), P["glow"], seg=14, rings=7)
        sphere("RoundEarCore", (ex, hy_c - 0.080, ez), (0.032, 0.016, 0.032), P["accent_glow"],
               seg=14, rings=7)
        # concentric sonic rings floating beside the head
        torus("SonicRing1", (s * (hx + 0.075), hy_c, zc), hx * 0.42, 0.012, P["glow"],
              rot=(0, math.pi / 2, 0), maj_seg=16, min_seg=4)
        torus("SonicRing2", (s * (hx + 0.135), hy_c, zc), hx * 0.58, 0.009, P["accent_glow"],
              rot=(0, math.pi / 2, 0), maj_seg=16, min_seg=4)
        # speaker shoulder armor
        spx = s * (C["tw"] * 0.5 + 0.075)
        spz = C["torso_z"] + 0.13
        box("SpeakerBox", (spx, 0.0, spz), (0.125, 0.18, 0.17), P["white"], bevel=0.04, seg=2,
            sharp=None, weighted=False)
        cyl("SpeakerCone", (spx + s * 0.065, 0.0, spz), 0.076, 0.055, P["dark"],
            rot=(0, math.pi / 2, 0), verts=16, bevel=0.012, seg=2)
        torus("SpeakerRing", (spx + s * 0.095, 0.0, spz), 0.076, 0.013, P["accent_glow"],
              rot=(0, math.pi / 2, 0), maj_seg=16, min_seg=5)
        sphere("SpeakerCore", (spx + s * 0.098, 0.0, spz), (0.016, 0.036, 0.036), P["glow"],
               seg=14, rings=7)
        box("SpeakerStripe", (spx, 0.0, spz + 0.088), (0.07, 0.10, 0.018), P["main"],
            bevel=0.008, seg=2, sharp=None, weighted=False)
        # hip shield pads
        box("HipPad", (s * (C["leg_x"] + 0.085), 0.0, C["pelvis_z"] + 0.0), (0.055, 0.15, 0.14),
            P["main"], bevel=0.025, seg=3, sharp=None, weighted=False)

    # headband between the ears
    arc_tube("EchoBand", (0, hy_c + 0.005, hz_c + 0.01), hx + 0.022, 18.0, 162.0, 6, 0.024,
             P["main"], seg=10, rings=5)
    # small antenna on top with glowing tip
    capsule("EarAntenna", (0, hy_c, ztop - 0.01), (0, hy_c, ztop + 0.10), 0.012, P["dark"], seg=8, rings=4)
    sphere("EarAntennaTip", (0, hy_c, ztop + 0.11), (0.03, 0.03, 0.03), P["accent_glow"], seg=12, rings=6)

    # --- round shield backpack
    shz = C["torso_z"] + 0.04
    cyl("ShieldPack", (0, 0.215, shz), 0.19, 0.065, P["white"], rot=(math.pi / 2, 0, 0), verts=20,
        bevel=0.02, seg=2)
    torus("ShieldRing", (0, 0.252, shz), 0.155, 0.018, P["glow"], rot=(math.pi / 2, 0, 0),
          maj_seg=20, min_seg=5)
    cyl("ShieldInner", (0, 0.248, shz), 0.115, 0.025, P["main"], rot=(math.pi / 2, 0, 0), verts=16,
        bevel=0.012, seg=2)
    sphere("ShieldCore", (0, 0.267, shz), (0.045, 0.022, 0.045), P["accent_glow"], seg=12, rings=6)

    # --- chest emitter ring + soundwave chevrons
    torus("ChestEmitter", (0, C["front"] - 0.055, C["chest_z"]), 0.086, 0.013, P["accent_glow"],
          rot=(math.pi / 2, 0, 0), maj_seg=16, min_seg=5)
    for k in range(2):
        chevron("SoundWave%d" % k, (0, C["front"] - 0.04, C["torso_z"] - 0.155 + k * 0.03),
                0.13 - k * 0.03, 0.035, 0.018, 0.016, P["glow"], point_up=False)

    # --- mic boom from left ear to cheek
    mic_tip = (-hx * 0.58, hy_c - hy - 0.02, hz_c - 0.10)
    capsule("MicBoom", (-(hx + 0.025), hy_c - 0.04, hz_c - 0.055), mic_tip, 0.010, P["dark"], seg=8, rings=4)
    sphere("MicTip", mic_tip, (0.028, 0.024, 0.028), P["accent_glow"], seg=10, rings=5)

    # --- green trim bands on arms & boots
    for s in (-1, 1):
        box("BootBand", (s * C["shoe_x"], -0.11 * C["boot"], 0.11 * C["boot"]),
            (0.16 * C["boot"], 0.05, 0.045), P["main"], bevel=0.012, seg=2, sharp=None, weighted=False)


HEROES = [
    ("mira", "Mira", 1.32, build_mira),
    ("blaze", "Blaze", 1.30, build_blaze),
    ("luna", "Luna", 1.32, build_luna),
    ("volt", "Volt", 1.27, build_volt),
    ("echo", "Echo", 1.30, build_echo),
]


# ------------------------------------------------------------------ finalize + verify

def bbox_world(obj):
    mw = obj.matrix_world
    xs, ys, zs = [], [], []
    for v in obj.data.vertices:
        w = mw @ v.co
        xs.append(w.x); ys.append(w.y); zs.append(w.z)
    return (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))


def finalize_hero(name, target_h):
    obj = finalize_asset(name)
    select_only(obj)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    mn, mx = bbox_world(obj)
    h = mx[2] - mn[2]
    sc = target_h / h
    obj.scale = (sc, sc, sc)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    mn, mx = bbox_world(obj)
    obj.location.z -= mn[2]
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    bpy.context.view_layer.update()
    return obj


def parse_glb(path):
    data = open(path, "rb").read()
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    off = 12
    js = None
    while off < length:
        clen, ctype = struct.unpack_from("<II", data, off)
        chunk = data[off + 8: off + 8 + clen]
        if ctype == 0x4E4F534A:
            js = json.loads(chunk.decode("utf-8"))
        off += 8 + clen + ((4 - clen % 4) % 4)
    mats = js.get("materials", [])
    total_tris = 0
    prims = 0
    gmin = [1e9] * 3
    gmax = [-1e9] * 3
    for mesh in js.get("meshes", []):
        for p in mesh.get("primitives", []):
            prims += 1
            acc = js["accessors"][p["attributes"]["POSITION"]]
            pmin = acc.get("min"); pmax = acc.get("max")
            if pmin and pmax:
                for i in range(3):
                    gmin[i] = min(gmin[i], pmin[i]); gmax[i] = max(gmax[i], pmax[i])
            if "indices" in p:
                total_tris += js["accessors"][p["indices"]]["count"] // 3
    emis = []
    for m in mats:
        ef = m.get("emissiveFactor")
        es = m.get("extensions", {}).get("KHR_materials_emissive_strength", {}).get("emissiveStrength", 0)
        if ef and max(ef) > 0.01 and (es or 1.0) > 0.01:
            emis.append(m.get("name"))
    return {
        "magic": magic.decode("ascii", "replace"), "version": version,
        "declared_length": length, "actual_length": len(data),
        "nodes": [n.get("name") for n in js.get("nodes", [])],
        "mesh_count": len(js.get("meshes", [])), "primitive_count": prims,
        "materials_count": len(mats),
        "materials": [m.get("name") for m in mats],
        "emissive_materials": emis,
        "total_triangles": total_tris,
        "gltf_bbox_min": [round(x, 4) for x in gmin],
        "gltf_bbox_max": [round(x, 4) for x in gmax],
        "gltf_bbox_size_xyz": [round(gmax[i] - gmin[i], 4) for i in range(3)],
    }


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    report = []
    for hid, name, target_h, fn in HEROES:
        if ONLY is not None and hid not in ONLY:
            continue
        print("=== BUILD %s (%s) ===" % (hid, name), flush=True)
        try:
            cleanup_all()
            fn()
            obj = finalize_hero(name, target_h)
            st = stats_of(obj)
            glb_path = os.path.join(OUT_DIR, "%s.glb" % hid).replace("\\", "/")
            blend_path = os.path.join(OUT_DIR, "blend", "%s.blend" % hid).replace("\\", "/")
            os.makedirs(os.path.dirname(blend_path), exist_ok=True)
            bpy.ops.wm.save_as_mainfile(filepath=blend_path, check_existing=False)
            select_only(obj)
            bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=True,
                                      export_apply=True, export_yup=True, export_materials="EXPORT")
            glb = parse_glb(glb_path)
            entry = {
                "id": hid, "name": name, "file": "%s.glb" % hid, "path": glb_path,
                "size_bytes": os.path.getsize(glb_path),
                "blender": {"vertices": st["vertices"], "tris": st["tris"],
                            "materials": [m["name"] for m in st["materials"]],
                            "emissive_materials": [m["name"] for m in st["materials"] if m.get("is_emissive")],
                            "bbox_min": st["bbox_blender_xyz"]["min"],
                            "bbox_max": st["bbox_blender_xyz"]["max"],
                            "bbox_size": st["bbox_blender_xyz"]["size"]},
                "glb": glb,
                "checks": {
                    "exists": os.path.exists(glb_path),
                    "magic_ok": glb["magic"] == "glTF" and glb["version"] == 2 and glb["actual_length"] == glb["declared_length"],
                    "height_ok": 1.245 <= glb["gltf_bbox_size_xyz"][1] <= 1.355,
                    "feet_y0": abs(glb["gltf_bbox_min"][1]) <= 0.008,
                    "tris_ok": 5000 <= glb["total_triangles"] <= 18000,
                    "emissive_present": len(glb["emissive_materials"]) >= 2,
                    "front_plus_z": glb["gltf_bbox_max"][2] > 0.12,
                },
            }
            report.append(entry)
            print("HERO_RESULT " + json.dumps({
                "id": hid, "size": entry["size_bytes"], "tris": glb["total_triangles"],
                "height": glb["gltf_bbox_size_xyz"][1], "min_y": glb["gltf_bbox_min"][1],
                "materials": glb["materials_count"], "emissive": glb["emissive_materials"],
                "checks": entry["checks"]}, ensure_ascii=False), flush=True)
        except Exception as e:
            print("HERO_FAIL %s: %s" % (hid, repr(e)), flush=True)
            traceback.print_exc()
            report.append({"id": hid, "name": name, "error": repr(e), "trace": traceback.format_exc()})
    rp = os.path.join(OUT_DIR, "roster_report.json")
    with open(rp, "w", encoding="utf-8") as f:
        json.dump(report, f, ensure_ascii=False, indent=2)
    print("ROSTER_DONE count=%d report=%s" % (len(report), rp), flush=True)


main()
