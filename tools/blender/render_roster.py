# Render roster portraits (256x256 RGBA) and a lineup contact sheet with Blender Cycles CPU.
# Usage:
#   blender --background --factory-startup --python render_roster.py -- portraits <heroes_dir> <out_dir> [ids...]
#   blender --background --factory-startup --python render_roster.py -- lineup <heroes_dir> <out_file>
import sys, os, math, json, time
import bpy
from mathutils import Vector

ARGV = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
MODE = ARGV[0] if len(ARGV) > 0 else "portraits"
HEROES_DIR = ARGV[1] if len(ARGV) > 1 else "."
OUT = ARGV[2] if len(ARGV) > 2 else "."
IDS = ARGV[3:] if len(ARGV) > 3 else []

THEME = {
    "nova":  ((0.10, 0.68, 1.00), (1.00, 0.30, 0.03)),
    "mira":  ((0.10, 1.00, 0.85), (0.30, 0.85, 0.72)),
    "blaze": ((1.00, 0.18, 0.04), (1.00, 0.46, 0.05)),
    "luna":  ((0.66, 0.36, 1.00), (1.00, 0.86, 0.42)),
    "volt":  ((0.20, 0.56, 1.00), (1.00, 0.86, 0.14)),
    "echo":  ((0.16, 1.00, 0.52), (0.50, 1.00, 0.78)),
}
ORDER = ["nova", "mira", "blaze", "luna", "volt", "echo"]


def glb_path(hid):
    if hid == "nova":
        return os.path.join(os.path.dirname(HEROES_DIR), "hero.glb").replace("\\", "/")
    return os.path.join(HEROES_DIR, hid + ".glb").replace("\\", "/")


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass
    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.015, 0.018, 0.045, 1.0)
    bg.inputs["Strength"].default_value = 0.5
    return scene


def import_hero(hid, offset=(0, 0, 0)):
    bpy.ops.import_scene.gltf(filepath=glb_path(hid))
    objs = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    root = bpy.data.objects.new("Root_" + hid, None)
    bpy.context.collection.objects.link(root)
    for o in objs:
        o.parent = root
    root.location = Vector(offset)
    bpy.context.view_layer.update()
    return root, objs


def add_area(name, pos, aim, energy, size_m, color):
    bpy.ops.object.light_add(type="AREA", location=pos)
    L = bpy.context.active_object
    L.name = name
    L.data.energy = energy
    L.data.size = size_m
    L.data.color = color
    L.rotation_euler = (Vector(aim) - Vector(pos)).to_track_quat("-Z", "Y").to_euler()
    return L


def render_portrait(_unused, hid):
    scene = reset_scene()
    root, objs = import_hero(hid)
    # bounds
    mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            for i in range(3):
                mn[i] = min(mn[i], w[i]); mx[i] = max(mx[i], w[i])
    center = (mn + mx) * 0.5
    height = mx.z - mn.z

    scene.render.resolution_x = 256
    scene.render.resolution_y = 256
    scene.cycles.samples = 28
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"

    # camera: front 3/4, slightly above chest, fit full figure with margin
    az = math.radians(20.0)
    el = math.radians(7.0)
    lens = 65.0
    sensor = 36.0
    fit_h = height * 1.16
    # vertical fov for 1:1 sensor fit
    fov = 2.0 * math.atan((sensor * 0.5) / lens)
    dist = fit_h * 0.5 / math.tan(fov * 0.5)
    target = Vector((0.0, 0.0, height * 0.50))
    cam_dir = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    bpy.ops.object.camera_add(location=target + cam_dir * dist)
    cam = bpy.context.active_object
    cam.data.lens = lens
    cam.data.sensor_width = sensor
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    main_col, accent_col = THEME.get(hid, ((0.5, 0.7, 1.0), (1.0, 0.5, 0.2)))
    scene.view_settings.exposure = -0.35
    add_area("Key", target + Vector((-1.9, -2.6, 1.9)), target, 130.0, 1.8, (1.0, 0.96, 0.90))
    add_area("Fill", target + Vector((2.4, -2.2, 0.9)), target, 55.0, 2.2, (0.62, 0.78, 1.0))
    add_area("RimL", target + Vector((-2.2, 2.2, 1.7)), target, 420.0, 1.6, main_col)
    add_area("RimR", target + Vector((2.3, 1.9, 1.4)), target, 340.0, 1.6, accent_col)
    # faint glowing ground disc to catch the feet
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.42, depth=0.02, location=(0, 0, 0.01))
    disc = bpy.context.active_object
    m = bpy.data.materials.new("StageGlow")
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.02, 0.025, 0.05, 1)
    ekey = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
    bsdf.inputs[ekey].default_value = (main_col[0], main_col[1], main_col[2], 1)
    bsdf.inputs["Emission Strength"].default_value = 2.0
    bsdf.inputs["Roughness"].default_value = 0.3
    disc.data.materials.append(m)

    path = os.path.join(OUT, hid + ".png").replace("\\", "/")
    scene.render.filepath = path
    t0 = time.time()
    bpy.ops.render.render(write_still=True)
    print("PORTRAIT %s %s %.1fs" % (hid, path, time.time() - t0), flush=True)


def render_lineup():
    scene = reset_scene()
    ids = IDS if IDS else ORDER
    for i, hid in enumerate(ids):
        x = (i - (len(ids) - 1) * 0.5) * 1.12
        import_hero(hid, (x, 0.0, 0.0))
    bpy.context.view_layer.update()
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 620
    scene.cycles.samples = 36
    scene.render.film_transparent = False

    # ground plane
    bpy.ops.mesh.primitive_plane_add(size=80, location=(0, 0, 0))
    ground = bpy.context.active_object
    gm = bpy.data.materials.new("Ground")
    gm.use_nodes = True
    gb = next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    gb.inputs["Base Color"].default_value = (0.020, 0.025, 0.055, 1)
    gb.inputs["Roughness"].default_value = 0.32
    gb.inputs["Metallic"].default_value = 0.25
    ground.data.materials.append(gm)

    # lineup row: camera front, slight above
    target = Vector((0.0, 0.0, 0.72))
    az = math.radians(0.0)
    el = math.radians(8.0)
    lens = 50.0
    sensor = 36.0
    aspect = 1600.0 / 620.0
    half_w = 0.5 * len(ids) * 1.12 + 0.35
    half_fov_h = math.atan((sensor * 0.5) / lens)
    half_fov_v = math.atan(math.tan(half_fov_h) / aspect)
    dist = max(half_w / math.tan(half_fov_h), 1.0 / math.tan(half_fov_v))
    cam_dir = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    bpy.ops.object.camera_add(location=target + cam_dir * dist)
    cam = bpy.context.active_object
    cam.data.lens = lens
    cam.data.sensor_width = sensor
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    for i, hid in enumerate(ids):
        x = (i - (len(ids) - 1) * 0.5) * 1.12
        main_col, accent_col = THEME.get(hid, ((0.5, 0.7, 1.0), (1.0, 0.5, 0.2)))
        add_area("Rim_" + hid, (x - 0.5, 1.4, 1.5), (x, 0.0, 1.0), 70.0, 0.8, main_col)
    add_area("KeyL", (-4.5, -6.0, 5.0), (0, 0, 0.9), 900.0, 5.0, (1.0, 0.96, 0.92))
    add_area("KeyR", (4.5, -6.0, 5.0), (0, 0, 0.9), 800.0, 5.0, (0.90, 0.94, 1.0))
    add_area("TopFill", (0.0, -1.0, 5.5), (0, 0, 0.8), 350.0, 5.0, (0.85, 0.90, 1.0))

    path = OUT.replace("\\", "/")
    scene.render.filepath = path
    t0 = time.time()
    bpy.ops.render.render(write_still=True)
    print("LINEUP %s %.1fs" % (path, time.time() - t0), flush=True)


if MODE == "portraits":
    os.makedirs(OUT, exist_ok=True)
    for hid in (IDS if IDS else ORDER):
        render_portrait(None, hid)
    print("PORTRAITS_DONE", flush=True)
elif MODE == "lineup":
    render_lineup()
    print("LINEUP_DONE", flush=True)
