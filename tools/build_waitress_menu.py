"""Build the detailed standing waitress used only by the start menu.

The approved VRM keeps its original fitted outfit, face, hair, UVs, and full-
resolution textures. Skin, fabric, and shoes are converted from the source's
unlit shaders to PBR with their original normal maps. Only the body/outfit mesh
is subdivided; the detailed face and hair topology is left unchanged.

Run with Blender 5.x:
    flatpak run --filesystem=/home/tobiashl/Downloads \
        --filesystem=/tmp/vrm-research \
        --filesystem="$PWD" org.blender.Blender \
        --background --factory-startup --python-exit-code 1 \
        --python tools/build_waitress_menu.py -- \
        --model /home/tobiashl/Downloads/7265091713522225902.vrm \
        --output /tmp/vrm-research/waitress-menu/driver_female_menu

The script writes <output>.glb, <output>.blend, <output>_rigged.blend, extracted
full-resolution textures, and full/body/face/side verification renders.
"""

import argparse
import json
import os
from pathlib import Path
import re
import struct
import sys

import bpy
from mathutils import Matrix, Vector

TOOLS_DIR = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(TOOLS_DIR))
from waitress_source import validate_waitress_source

parser = argparse.ArgumentParser()
parser.add_argument("--model", required=True, type=Path)
parser.add_argument("--output", required=True, type=Path)
parser.add_argument("--body-subdivision", type=int, choices=(2,), default=2)
parser.add_argument("--views", default="full,body,face,side", help="Comma-separated verification renders")
args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])

# The CLI takes a base path and always appends .glb. Use that exact path for
# export and post-processing; Path.with_suffix() could target a different file.
glb_path = Path(str(args.output) + ".glb")
seated_path = TOOLS_DIR.parent / "assets" / "models" / "driver_female.glb"
if glb_path.resolve() == seated_path.resolve():
    raise RuntimeError("Refusing to overwrite the seated racing model: " + str(seated_path))

source_metadata = validate_waitress_source(args.model)
args.output.parent.mkdir(parents=True, exist_ok=True)
texture_dir = args.output.parent / (args.output.name + "_textures")
texture_dir.mkdir(parents=True, exist_ok=True)

source_data = args.model.read_bytes()
json_length = struct.unpack_from("<I", source_data, 12)[0]
document = json.loads(source_data[20:20 + json_length])
bin_header = 20 + json_length
bin_length, bin_type = struct.unpack_from("<II", source_data, bin_header)
if bin_type != 0x004E4942:
    raise RuntimeError("VRM binary chunk is missing")
bin_start = bin_header + 8


def safe_name(value):
    return re.sub(r"[^A-Za-z0-9_.-]+", "_", value)


image_paths = {}
for index, image_info in enumerate(document.get("images", [])):
    if "bufferView" not in image_info or image_info.get("name") == "Thumbnail":
        continue
    view = document["bufferViews"][image_info["bufferView"]]
    offset = bin_start + view.get("byteOffset", 0)
    raw = source_data[offset:offset + view["byteLength"]]
    name = safe_name(image_info.get("name", "image_%02d" % index))
    path = texture_dir / ("%02d_%s.png" % (index, name))
    path.write_bytes(raw)
    image_paths[index] = path


def image_index_for_texture(texture_info):
    if not texture_info or "index" not in texture_info:
        return None
    texture = document["textures"][texture_info["index"]]
    return texture.get("source")


def source_material_for(material):
    name = material.name if hasattr(material, "name") else material.get("name", "")
    base_name = re.sub(r"\.\d{3}$", "", name)
    for candidate in document.get("materials", []):
        if candidate.get("name", "") == base_name:
            return candidate
    return None


def load_image(index, non_color=False):
    path = image_paths[index]
    image = bpy.data.images.load(str(path), check_existing=True)
    image.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    return image


def convert_to_pbr(material, source_material):
    name = material.name
    is_skin = "Body_00_SKIN" in name or "Face_00_SKIN" in name
    is_fabric = "Tops_01_CLOTH" in name
    is_shoes = "Shoes_01_CLOTH" in name
    pbr = source_material.get("pbrMetallicRoughness", {})
    base_index = image_index_for_texture(pbr.get("baseColorTexture"))
    normal_index = image_index_for_texture(source_material.get("normalTexture"))
    if base_index is None:
        raise RuntimeError("Missing base-color texture for " + name)

    material.use_nodes = True
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    nodes.clear()
    output = nodes.new("ShaderNodeOutputMaterial")
    output.location = (620, 40)
    shader = nodes.new("ShaderNodeBsdfPrincipled")
    shader.location = (300, 40)
    shader.inputs["Metallic"].default_value = 0.0
    shader.inputs["Roughness"].default_value = 0.60 if is_skin else (0.80 if is_fabric else 0.36)
    if "Specular IOR Level" in shader.inputs:
        shader.inputs["Specular IOR Level"].default_value = 0.32 if is_skin else (0.24 if is_fabric else 0.48)
    links.new(shader.outputs["BSDF"], output.inputs["Surface"])

    base = nodes.new("ShaderNodeTexImage")
    base.name = "FullResolutionBaseColor"
    base.label = "Original full-resolution base color"
    base.location = (-520, 180)
    base.image = load_image(base_index)
    links.new(base.outputs["Color"], shader.inputs["Base Color"])
    links.new(base.outputs["Alpha"], shader.inputs["Alpha"])

    normal_image_name = document["images"][normal_index].get("name", "") if normal_index is not None else ""
    if normal_index is not None and not normal_image_name.startswith("Shader_None"):
        normal = nodes.new("ShaderNodeTexImage")
        normal.name = "FullResolutionNormal"
        normal.label = "Original full-resolution normal map"
        normal.location = (-520, -180)
        normal.image = load_image(normal_index, non_color=True)
        normal_map = nodes.new("ShaderNodeNormalMap")
        normal_map.location = (-80, -160)
        normal_map.inputs["Strength"].default_value = 0.70 if is_skin else (0.45 if is_fabric else 0.55)
        links.new(normal.outputs["Color"], normal_map.inputs["Color"])
        links.new(normal_map.outputs["Normal"], shader.inputs["Normal"])

    alpha_mode = source_material.get("alphaMode", "OPAQUE")
    if alpha_mode != "OPAQUE":
        if hasattr(material, "surface_render_method"):
            material.surface_render_method = "DITHERED"
        if hasattr(material, "alpha_threshold"):
            material.alpha_threshold = float(source_material.get("alphaCutoff", 0.5))
        if hasattr(material, "use_transparent_shadow"):
            material.use_transparent_shadow = True
    print(
        "PBR_MATERIAL", name,
        "base=", document["images"][base_index].get("name"),
        "normal=", normal_image_name or "none",
        "roughness=", shader.inputs["Roughness"].default_value,
    )


def restore_source_alpha_modes(path):
    """Blender exports dithered alpha as BLEND; restore the VRM's MASK mode."""
    data = path.read_bytes()
    json_length = struct.unpack_from("<I", data, 12)[0]
    exported = json.loads(data[20:20 + json_length])
    bin_header = 20 + json_length
    restored = []
    for material in exported.get("materials", []):
        if "KHR_materials_unlit" in material.get("extensions", {}):
            continue
        source_material = source_material_for(material)
        if source_material is None:
            continue
        alpha_mode = source_material.get("alphaMode", "OPAQUE")
        if alpha_mode == "MASK":
            material["alphaMode"] = "MASK"
            material["alphaCutoff"] = float(source_material.get("alphaCutoff", 0.5))
            restored.append(material.get("name", ""))
    if not restored:
        return
    json_bytes = json.dumps(exported, separators=(",", ":")).encode("utf-8")
    json_bytes += b" " * ((-len(json_bytes)) % 4)
    bin_chunk = data[bin_header:]
    total_length = 12 + 8 + len(json_bytes) + len(bin_chunk)
    header = struct.pack("<III", 0x46546C67, 2, total_length)
    path.write_bytes(header + struct.pack("<II", len(json_bytes), 0x4E4F534A) + json_bytes + bin_chunk)
    print("RESTORED_ALPHA_MASK", restored)


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(args.model))
scene = bpy.context.scene
for obj in list(scene.objects):
    if obj.type == "MESH" and obj.name.startswith("Icosphere"):
        bpy.data.objects.remove(obj, do_unlink=True)

for material in bpy.data.materials:
    if not material.use_nodes:
        continue
    source_material = source_material_for(material)
    if source_material is None:
        continue
    name = material.name
    if any(token in name for token in ("Body_00_SKIN", "Face_00_SKIN", "Tops_01_CLOTH", "Shoes_01_CLOTH")):
        convert_to_pbr(material, source_material)

body = next(obj for obj in scene.objects if obj.type == "MESH" and obj.name.startswith("Body"))
face = next(obj for obj in scene.objects if obj.type == "MESH" and obj.name.startswith("Face"))
hair = next(obj for obj in scene.objects if obj.type == "MESH" and obj.name.startswith("Hair"))
armature = next(obj for obj in scene.objects if obj.type == "ARMATURE")

# glTF stores triangles. Rejoin compatible pairs before Catmull-Clark so the
# original fitted clothes subdivide cleanly instead of forming triangular pins.
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
before_polygons = len(body.data.polygons)
bpy.ops.mesh.tris_convert_to_quads(face_threshold=0.698, shape_threshold=0.698)
bpy.ops.object.mode_set(mode="OBJECT")
for polygon in body.data.polygons:
    polygon.use_smooth = True
print("BODY_TOPOLOGY", before_polygons, "->", len(body.data.polygons), "polygons")
subdivision = body.modifiers.new("Detailed fitted body and clothing", "SUBSURF")
subdivision.subdivision_type = "CATMULL_CLARK"
subdivision.levels = args.body_subdivision
subdivision.render_levels = args.body_subdivision
subdivision.use_limit_surface = True


def rotate_joint(bone_name, child_name, direction):
    pose_bone = armature.pose.bones[bone_name]
    child = armature.pose.bones.get(child_name)
    rest_head = pose_bone.bone.head_local.copy()
    rest_child = child.bone.head_local.copy() if child is not None else pose_bone.bone.tail_local.copy()
    rest_vector = rest_child - rest_head
    length = rest_vector.length
    current_head = pose_bone.head.copy()
    desired = Vector(direction).normalized()
    target = current_head + desired * length
    rotation = rest_vector.normalized().rotation_difference(desired)
    pose_bone.matrix = (
        Matrix.Translation(current_head)
        @ rotation.to_matrix().to_4x4()
        @ Matrix.Translation(-rest_head)
        @ pose_bone.bone.matrix_local
    )
    bpy.context.view_layer.update()
    endpoint = child.head if child is not None else pose_bone.tail
    error = (endpoint - target).length
    if error > 0.001:
        raise RuntimeError("Pose joint %s missed target by %f" % (bone_name, error))
    print("STANDING_JOINT", bone_name, "endpoint", tuple(endpoint))
    return endpoint.copy()


# Keep the source's straight legs and neutral spine. Relax only the arms and
# hands so the menu reads as a natural standing character rather than a T-pose.
for side, prefix in ((-1.0, "L"), (1.0, "R")):
    rotate_joint(
        "J_Bip_" + prefix + "_UpperArm",
        "J_Bip_" + prefix + "_LowerArm",
        (side * 0.24, 0.11, -0.965),
    )
    rotate_joint(
        "J_Bip_" + prefix + "_LowerArm",
        "J_Bip_" + prefix + "_Hand",
        (side * 0.28, 0.48 if prefix == "L" else 0.44, -0.83),
    )
    rotate_joint(
        "J_Bip_" + prefix + "_Hand",
        "J_Bip_" + prefix + "_Middle1",
        (side * 0.14, 0.42, -0.90),
    )
    # Align the knuckles gently, then relax the distal joints instead of
    # leaving the source T-pose's fully splayed fingertips.
    for finger, spread in (("Index", 0.00), ("Middle", 0.02), ("Ring", 0.04), ("Little", 0.06)):
        base = "J_Bip_" + prefix + "_" + finger
        rotate_joint(base + "1", base + "2", (side * spread, 0.35, -0.94))
        rotate_joint(base + "2", base + "3", (side * 0.04, 0.30, -0.95))
        rotate_joint(base + "3", base + "3_end", (side * 0.02, 0.40, -0.92))
    thumb = "J_Bip_" + prefix + "_Thumb"
    rotate_joint(thumb + "2", thumb + "3", (-side * 0.10, 0.20, -0.97))
    rotate_joint(thumb + "3", thumb + "3_end", (-side * 0.15, 0.30, -0.94))

bpy.context.view_layer.update()
root = bpy.data.objects.new("WaitressMenu", None)
scene.collection.objects.link(root)
root["avatar_type"] = "female"
root["adult_age"] = 21
root["pose"] = "standing_menu"
root["body_detail"] = "Original fitted outfit; full-resolution PBR; body subdivision %d" % args.body_subdivision
for key, value in source_metadata.items():
    root[key] = value

bpy.ops.wm.save_as_mainfile(filepath=str(args.output) + "_rigged.blend", compress=True)

# Bake the posed, subdivided meshes into a static menu-only model. The seated
# racing GLB is not touched and keeps its own optimized geometry.
depsgraph = bpy.context.evaluated_depsgraph_get()
originals = list(scene.objects)
static_objects = []
for obj in originals:
    if obj.type != "MESH":
        continue
    evaluated = obj.evaluated_get(depsgraph)
    mesh = bpy.data.meshes.new_from_object(evaluated, depsgraph=depsgraph)
    static = bpy.data.objects.new(obj.name + "_static", mesh)
    scene.collection.objects.link(static)
    static.matrix_world = evaluated.matrix_world
    static_objects.append(static)
for obj in originals:
    if obj != root:
        bpy.data.objects.remove(obj, do_unlink=True)

bpy.ops.object.select_all(action="DESELECT")
for obj in static_objects:
    obj.select_set(True)
bpy.context.view_layer.objects.active = static_objects[0]
bpy.ops.object.join()
joined = bpy.context.view_layer.objects.active
joined.name = "WaitressMenuMesh"
joined.parent = root
bpy.ops.object.material_slot_remove_unused()
bpy.data.orphans_purge(do_recursive=True)
bpy.context.view_layer.update()

points = [joined.matrix_world @ Vector(corner) for corner in joined.bound_box]
minimum = Vector(tuple(min(point[index] for point in points) for index in range(3)))
maximum = Vector(tuple(max(point[index] for point in points) for index in range(3)))
size = maximum - minimum
print("MENU_BOUNDS", tuple(minimum), tuple(maximum), "size", tuple(size))
print("MENU_MESH", len(joined.data.vertices), len(joined.data.polygons), "materials", len(joined.data.materials))
if size.z < 1.35 or size.x > 1.05:
    raise RuntimeError("Menu model is not in the expected relaxed standing pose: " + str(tuple(size)))
if len(joined.data.polygons) < 50_000:
    raise RuntimeError("Body subdivision did not produce the expected detail increase")

bpy.ops.object.select_all(action="DESELECT")
root.select_set(True)
joined.select_set(True)
bpy.context.view_layer.objects.active = root
bpy.ops.export_scene.gltf(
    filepath=str(glb_path),
    export_format="GLB",
    use_selection=True,
    export_apply=True,
    export_extras=True,
    export_yup=True,
    export_animations=False,
    export_cameras=False,
    export_lights=False,
    export_texcoords=True,
    export_normals=True,
    export_tangents=True,
)
restore_source_alpha_modes(glb_path)
print("MENU_GLB_EXPORTED", str(glb_path), os.path.getsize(glb_path))

# Studio render setup for visual verification.
center = (minimum + maximum) * 0.5
height = size.z
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.threads_mode = "FIXED"
scene.render.threads = 4
scene.render.image_settings.file_format = "PNG"
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = "AgX"
world = bpy.data.worlds.new("Waitress Menu World")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.20, 0.24, 0.30, 1.0)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.45
scene.world = world


def point_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


for name, location, energy, size_value in (
    ("Key", (1.8, 3.0, 3.4), 260.0, 2.2),
    ("Fill", (-2.2, 1.4, 2.0), 170.0, 2.0),
    ("Rim", (0.0, -2.2, 2.8), 240.0, 1.8),
):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = energy
    data.shape = "DISK"
    data.size = size_value
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = location
    point_at(obj, center)

bpy.ops.mesh.primitive_plane_add(size=200.0, location=(center.x, center.y, minimum.z - 0.005))
ground = bpy.context.object
ground.name = "Menu Render Ground"
ground_mat = bpy.data.materials.new("Menu Render Ground Material")
ground_mat.use_nodes = True
ground_shader = ground_mat.node_tree.nodes.get("Principled BSDF")
ground_shader.inputs["Base Color"].default_value = (0.12, 0.17, 0.22, 1.0)
ground_shader.inputs["Roughness"].default_value = 0.82
ground.data.materials.append(ground_mat)

camera_data = bpy.data.cameras.new("Waitress Menu Camera")
camera = bpy.data.objects.new("Waitress Menu Camera", camera_data)
scene.collection.objects.link(camera)
camera_data.type = "ORTHO"
scene.camera = camera
face_target = Vector((center.x, center.y, minimum.z + height * 0.88))
body_target = Vector((center.x, center.y, minimum.z + height * 0.53))
views = (
    ("full", center, Vector((2.2, 4.5, 1.2)), height * 1.18, (800, 1000)),
    ("body", body_target, Vector((1.6, 3.8, 0.55)), height * 0.58, (900, 900)),
    ("face", face_target, Vector((0.8, 3.0, 0.25)), height * 0.36, (700, 700)),
    ("side", center, Vector((4.0, 0.4, 1.0)), height * 1.18, (800, 1000)),
)
selected_views = {name.strip() for name in args.views.split(",") if name.strip()}
for suffix, target, offset, ortho, resolution in views:
    if suffix not in selected_views:
        continue
    camera.location = target + offset
    camera_data.ortho_scale = ortho
    point_at(camera, target)
    scene.render.resolution_x = resolution[0]
    scene.render.resolution_y = resolution[1]
    scene.render.filepath = str(args.output) + "_" + suffix + ".png"
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scene.render.filepath)

bpy.ops.wm.save_as_mainfile(filepath=str(args.output) + ".blend", compress=True)
print("WAITRESS_MENU_COMPLETE")
