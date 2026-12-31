"""Build one detailed, seated Basic Racer driver from an approved VRoid VRM.

Run with Blender after prepare_driver_textures.py. --output is a file prefix:
the script writes <output>.glb, <output>.blend, and two verification renders.
The default source profile is CC0 HairSample; --source-profile waitress selects
only the exact hash-checked, user-supplied waitress model and preserves its colors.
Example:
    flatpak run --filesystem="$PWD" --filesystem=/tmp/racer-drivers \
        org.blender.Blender --background --factory-startup --python-exit-code 1 \
        --python tools/build_detailed_driver.py -- \
        --model /tmp/racer-drivers/AvatarSample_B_Waitress.vrm \
        --textures /tmp/racer-drivers/female_textures \
        --output /tmp/racer-drivers/driver_female --gender female \
        --source-profile waitress
"""

import argparse
import json
import math
import os
import struct
import sys

import bpy
import bmesh
from mathutils import Vector, Matrix

TOOLS_DIR = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, TOOLS_DIR)
import create_models as utils
from waitress_source import validate_waitress_source

parser = argparse.ArgumentParser()
parser.add_argument("--model", required=True)
parser.add_argument("--textures", required=True)
parser.add_argument("--output", required=True)
parser.add_argument("--gender", choices=("female", "male"), required=True)
parser.add_argument("--source-profile", choices=("hairsample", "waitress"), default="hairsample")
args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
female = args.gender == "female"
label = "Female" if female else "Male"


def validate_cc0_source(path):
    with open(path, "rb") as handle:
        source_data = handle.read()
    if source_data[:4] != b"glTF":
        raise RuntimeError("Driver source must be a binary glTF/VRM file: " + path)
    json_length = struct.unpack_from("<I", source_data, 12)[0]
    document = json.loads(source_data[20:20 + json_length])
    meta = document.get("extensions", {}).get("VRM", {}).get("meta", {})
    if meta.get("licenseName") != "CC0":
        raise RuntimeError("Refusing unclear driver license in " + path)
    print("VALIDATED_CC0_SOURCE", meta.get("title", path))


if args.source_profile == "waitress":
    if not female:
        raise RuntimeError("The waitress source profile is only valid for the female driver")
    source_metadata = validate_waitress_source(args.model)
else:
    validate_cc0_source(args.model)
    source_metadata = {
        "reference": "VRoid HairSample_" + label + " (CC0)",
        "reference_url": "https://github.com/madjin/vrm-samples",
    }


def apply_source_metadata(node):
    node["avatar_type"] = args.gender
    node["adult_age"] = 21
    for key, value in source_metadata.items():
        node[key] = value


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=args.model)
scene = bpy.context.scene

# Replace the embedded textures with optimized versions from the selected profile.
with open(os.path.join(args.textures, "mapping.json"), "r", encoding="utf-8") as handle:
    texture_mapping = json.load(handle)
for old_image in list(bpy.data.images):
    key = old_image.name
    if key not in texture_mapping and "." in key:
        suffix = key.rsplit(".", 1)[-1]
        if suffix.isdigit():
            key = key.rsplit(".", 1)[0]
    if key not in texture_mapping:
        continue
    new_image = bpy.data.images.load(texture_mapping[key], check_existing=False)
    new_image.name = old_image.name + "_optimized"
    new_image.colorspace_settings.name = old_image.colorspace_settings.name
    new_image.alpha_mode = old_image.alpha_mode
    node_trees = [mat.node_tree for mat in bpy.data.materials if mat.use_nodes]
    node_trees.extend(bpy.data.node_groups)
    for tree in node_trees:
        for node in tree.nodes:
            if node.type == "TEX_IMAGE" and node.image == old_image:
                node.image = new_image
    if old_image.users == 0:
        bpy.data.images.remove(old_image)

for obj in list(scene.objects):
    if obj.type == "MESH" and obj.name.startswith("Icosphere"):
        bpy.data.objects.remove(obj, do_unlink=True)

body = next(obj for obj in scene.objects if obj.type == "MESH" and obj.name.startswith("Body"))
armature = next(obj for obj in scene.objects if obj.type == "ARMATURE")

# Remove the reference outfits while retaining the detailed skin, hands, and shoes.
bm = bmesh.new()
bm.from_mesh(body.data)
remove = []
for face in bm.faces:
    material = body.material_slots[face.material_index].material
    name = material.name if material else ""
    if "CLOTH" in name and "Shoes" not in name:
        remove.append(face)
bmesh.ops.delete(bm, geom=remove, context="FACES")
bm.to_mesh(body.data)
bm.free()
print("REMOVED_REFERENCE_OUTFIT_FACES", len(remove))

# Shared garment materials use the established game palette.
materials = {
    "suit": utils.material("Avatar_RacingSuit", utils.rgb("2f6fb3" if female else "d94b3d"), 0.08, 0.58),
    "dark": utils.material("Avatar_SuitPanels", utils.rgb("1d426e" if female else "8f2f2d"), 0.10, 0.64),
    "accent": utils.material("Avatar_Accent", utils.rgb("f2c14e" if female else "f4f4f4"), 0.12, 0.46),
    "glove": utils.material("Avatar_Gloves", utils.rgb("173454" if female else "702624"), 0.05, 0.70),
    "shoe": utils.material("Avatar_Shoes", utils.rgb("20242c"), 0.10, 0.60),
    "metal": utils.material("Avatar_Buckles", utils.rgb("d9e1e8"), 0.75, 0.25),
}

# Assign covered body regions to garment materials so no skin can peek through.
suit_body_index = len(body.data.materials)
body.data.materials.append(materials["suit"])
dark_body_index = len(body.data.materials)
body.data.materials.append(materials["dark"])
glove_index = len(body.data.materials)
body.data.materials.append(materials["glove"])
shoe_index = len(body.data.materials)
body.data.materials.append(materials["shoe"])
hip_z = armature.data.bones["J_Bip_C_Hips"].head_local.z
neck_z = armature.data.bones["J_Bip_C_Neck"].head_local.z
neck_radius = 0.065 if female else 0.075
torso_width = (
    armature.data.bones["J_Bip_R_UpperArm"].head_local
    - armature.data.bones["J_Bip_L_UpperArm"].head_local
).length
for prefix in ("L", "R"):
    hand = armature.data.bones["J_Bip_" + prefix + "_Hand"].head_local
    for polygon in body.data.polygons:
        center = sum((body.data.vertices[index].co for index in polygon.vertices), Vector()) / len(polygon.vertices)
        material = body.material_slots[polygon.material_index].material
        name = material.name if material else ""
        if abs(center.x) > abs(hand.x) - 0.025 and abs(center.z - hand.z) < 0.18:
            polygon.material_index = glove_index
        elif "Shoes" in name:
            polygon.material_index = shoe_index
        elif "SKIN" in name and center.z < hip_z + 0.02:
            polygon.material_index = dark_body_index
        elif "SKIN" in name and center.z < neck_z + 0.02 and abs(center.x) < torso_width * 0.85:
            if center.z < neck_z - 0.01 or abs(center.x) > neck_radius * 0.90:
                polygon.material_index = suit_body_index

def rotate_joint(bone_name, child_name, direction, verbose=False):
    pose_bone = armature.pose.bones[bone_name]
    child = armature.pose.bones.get(child_name)
    rest_head = pose_bone.bone.head_local.copy()
    # Some VRoid rigs omit distal *_end nodes. In that case the current bone's
    # tail is the same distal endpoint; existing child-based posing is unchanged.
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
    if verbose:
        print("JOINT", bone_name, "child", child_name, "endpoint", tuple(endpoint), "target", tuple(target))
    return endpoint.copy()


joint_positions = {}
for side, prefix in ((-1.0, "L"), (1.0, "R")):
    shoulder = armature.pose.bones["J_Bip_" + prefix + "_UpperArm"].head.copy()
    elbow = rotate_joint("J_Bip_" + prefix + "_UpperArm", "J_Bip_" + prefix + "_LowerArm", (side * 0.35, 0.55, -0.75), True)
    wrist = rotate_joint("J_Bip_" + prefix + "_LowerArm", "J_Bip_" + prefix + "_Hand", (-side * (0.15 if female else 0.25), 0.80, 0.15), True)
    rotate_joint("J_Bip_" + prefix + "_Hand", "J_Bip_" + prefix + "_Middle1", (-side * 0.10, 1.0, -0.35))
    for finger in ("Index", "Middle", "Ring", "Little"):
        base = "J_Bip_" + prefix + "_" + finger
        rotate_joint(base + "1", base + "2", (0.0, 0.65, -0.75))
        rotate_joint(base + "2", base + "3", (0.0, -0.15, -0.99))
        rotate_joint(base + "3", base + "3_end", (0.0, -0.75, -0.65))
    thumb = "J_Bip_" + prefix + "_Thumb"
    rotate_joint(thumb + "1", thumb + "2", (-side * 0.20, 0.60, -0.50))
    rotate_joint(thumb + "2", thumb + "3", (0.0, 0.20, -0.98))
    rotate_joint(thumb + "3", thumb + "3_end", (0.0, -0.80, -0.60))
    hip = armature.pose.bones["J_Bip_" + prefix + "_UpperLeg"].head.copy()
    knee = rotate_joint("J_Bip_" + prefix + "_UpperLeg", "J_Bip_" + prefix + "_LowerLeg", (side * 0.03, 1.0, 0.05), True)
    ankle = rotate_joint("J_Bip_" + prefix + "_LowerLeg", "J_Bip_" + prefix + "_Foot", (0.0, -0.50, -0.866), True)
    rotate_joint("J_Bip_" + prefix + "_Foot", "J_Bip_" + prefix + "_ToeBase", (0.0, 1.0, -0.15))
    joint_positions[prefix] = {
        "shoulder": shoulder,
        "elbow": elbow,
        "wrist": wrist,
        "hip": hip,
        "knee": knee,
        "ankle": ankle,
        "foot": armature.pose.bones["J_Bip_" + prefix + "_Foot"].head.copy(),
        "toe": armature.pose.bones["J_Bip_" + prefix + "_ToeBase"].head.copy(),
    }

suit_root = utils.empty("FittedRacingSuit")


def limb_mesh(name, start, end, radius_start, radius_end, material, parent=suit_root):
    start = Vector(start)
    end = Vector(end)
    direction = end - start
    length = direction.length
    sides = 20
    ring_data = ((0.0, 0.94), (0.18, 1.04), (0.48, 1.0), (0.78, 0.92), (1.0, 0.82))
    vertices = []
    for t, bulge in ring_data:
        radius = (radius_start * (1.0 - t) + radius_end * t) * bulge
        for index in range(sides):
            angle = utils.TAU * index / sides
            vertices.append((radius * math.cos(angle), radius * 0.88 * math.sin(angle), length * t))
    faces = []
    for ring in range(len(ring_data) - 1):
        for index in range(sides):
            nxt = (index + 1) % sides
            faces.append((ring * sides + index, ring * sides + nxt, (ring + 1) * sides + nxt, (ring + 1) * sides + index))
    faces.append(tuple(reversed(range(sides))))
    faces.append(tuple((len(ring_data) - 1) * sides + index for index in range(sides)))
    obj = utils.mesh_object(name, vertices, faces, material, parent, subdivision=2)
    obj.location = start
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector((0.0, 0.0, 1.0)).rotation_difference(direction.normalized())
    return obj


hips = armature.data.bones["J_Bip_C_Hips"].head_local.copy()
spine = armature.data.bones["J_Bip_C_Spine"].head_local.copy()
chest = armature.data.bones["J_Bip_C_Chest"].head_local.copy()
neck = armature.data.bones["J_Bip_C_Neck"].head_local.copy()
left_shoulder = joint_positions["L"]["shoulder"]
right_shoulder = joint_positions["R"]["shoulder"]
shoulder_width = (right_shoulder - left_shoulder).length
shoulder_z = (right_shoulder.z + left_shoulder.z) * 0.5
shoulder_y = (right_shoulder.y + left_shoulder.y) * 0.5
hip_width = (joint_positions["R"]["hip"] - joint_positions["L"]["hip"]).length
hip_half = hip_width * 1.05
neck_half = 0.065 if female else 0.075


# Tailored torso and pelvis cover the base body with a non-explicit racing outfit.
torso = utils.loft_z("RacingSuitTorso", [
    (hips.z - 0.10, hip_half * 1.15, 0.125, hips.y),
    (hips.z + 0.03, hip_half * 1.10, 0.130, hips.y),
    (spine.z + 0.06, shoulder_width * 0.60, 0.115 if female else 0.125, spine.y),
    (chest.z + 0.10, shoulder_width * (0.76 if female else 0.82), 0.155 if female else 0.165, chest.y),
    (shoulder_z - 0.035, shoulder_width * (0.82 if female else 0.86), 0.140 if female else 0.150, shoulder_y),
    (neck.z - 0.005, neck_half, 0.075, neck.y),
], materials["suit"], suit_root, sides=40, subdivision=2)
bm = bmesh.new()
bm.from_mesh(torso.data)
bm.faces.ensure_lookup_table()
bmesh.ops.delete(bm, geom=[bm.faces[-1]], context="FACES")
bm.to_mesh(torso.data)
bm.free()
solidify = torso.modifiers.new("Fabric thickness", "SOLIDIFY")
solidify.thickness = 0.008
utils.torus("NecklineTrim", (0.0, neck.y, neck.z - 0.005), neck_half * 1.10, 0.012, materials["dark"], suit_root, scale=(1.0, 0.85, 1.0))
utils.loft_z("RacingSuitPelvis", [
    (hips.z - 0.20, hip_half * 1.25, 0.145, hips.y),
    (hips.z - 0.02, hip_half * 1.25, 0.145, hips.y),
    (hips.z + 0.06, hip_half * 1.10, 0.130, hips.y),
], materials["dark"], suit_root, sides=40, subdivision=2)
utils.sphere("SuitGusset", (0.0, hips.y + 0.015, hips.z - 0.14), (hip_half * 0.85, 0.120, 0.110), materials["dark"], suit_root, segments=32, rings=16)
utils.loft_z("SuitBelt", [
    (hips.z + 0.05, hip_half * 1.16, 0.138, hips.y),
    (hips.z + 0.085, hip_half * 1.16, 0.138, hips.y),
], materials["dark"], suit_root, sides=40, subdivision=1)
utils.cube("SuitBuckle", (0.055, 0.022, 0.040), (0.0, hips.y + 0.140, hips.z + 0.07), materials["metal"], suit_root, 0.006)
utils.tube("SuitZipper", [(0.0, hips.y + 0.135, hips.z + 0.04), (0.0, spine.y + 0.125, spine.z + 0.06), (0.0, chest.y + 0.165, chest.z + 0.10), (0.0, neck.y + 0.085, neck.z - 0.02)], 0.006, materials["accent"], suit_root)
for side in (-1.0, 1.0):
    utils.tube("SuitChestStripe_" + str(side), [
        (side * shoulder_width * 0.62, shoulder_y + 0.140, shoulder_z - 0.04),
        (side * shoulder_width * 0.52, chest.y + 0.155, chest.z + 0.08),
        (side * shoulder_width * 0.36, spine.y + 0.120, spine.z + 0.04),
    ], 0.007, materials["accent"], suit_root)
utils.text_object("SuitNumber", "07", (-shoulder_width * 0.28, chest.y + 0.170, chest.z + 0.07), 0.055, materials["accent"], suit_root, utils.front_text_rotation())

for side, prefix in ((-1.0, "L"), (1.0, "R")):
    points = joint_positions[prefix]
    shoulder = points["shoulder"]
    elbow = points["elbow"]
    wrist = points["wrist"]
    if female and args.source_profile == "hairsample":
        sleeve_start = shoulder.lerp(elbow, -0.05)
        sleeve_end = shoulder.lerp(elbow, 0.60)
        limb_mesh("ShortSleeve_" + prefix, sleeve_start, sleeve_end, 0.056, 0.047, materials["suit"])
        cuff_direction = (elbow - shoulder).normalized()
        limb_mesh("SleeveCuff_" + prefix, sleeve_end - cuff_direction * 0.008, sleeve_end + cuff_direction * 0.008, 0.052, 0.052, materials["accent"])
        utils.tube("SleeveStripe_" + prefix, [shoulder + Vector((side * 0.052, 0.0, 0.0)), sleeve_end + Vector((side * 0.045, 0.0, 0.0))], 0.005, materials["accent"], suit_root)
    else:
        limb_mesh("UpperSleeve_" + prefix, shoulder.lerp(elbow, -0.08), elbow.lerp(shoulder, -0.08), 0.058, 0.049, materials["suit"])
        limb_mesh("LowerSleeve_" + prefix, elbow.lerp(wrist, -0.12), wrist.lerp(elbow, -0.06), 0.052, 0.038, materials["suit"])
        cuff_direction = (wrist - elbow).normalized()
        limb_mesh("GloveCuff_" + prefix, wrist - cuff_direction * 0.008, wrist + cuff_direction * 0.008, 0.038, 0.038, materials["accent"])
        utils.tube("ArmStripe_" + prefix, [shoulder + Vector((side * 0.056, 0.0, 0.0)), elbow + Vector((side * 0.048, 0.0, 0.0)), wrist + Vector((side * 0.034, 0.0, 0.0))], 0.006, materials["accent"], suit_root)
    hip = points["hip"]
    knee = points["knee"]
    ankle = points["ankle"]
    limb_mesh("RacingThigh_" + prefix, hip.lerp(knee, -0.20), knee.lerp(hip, -0.12), 0.098 if not female else 0.088, 0.078 if not female else 0.072, materials["dark"])
    limb_mesh("RacingShin_" + prefix, knee.lerp(ankle, -0.15), ankle.lerp(knee, -0.10), 0.075 if not female else 0.070, 0.054 if not female else 0.050, materials["dark"])
    utils.tube("LegStripe_" + prefix, [hip + Vector((side * 0.078, 0.0, 0.0)), knee + Vector((side * 0.065, 0.0, 0.0)), ankle + Vector((side * 0.045, 0.0, 0.0))], 0.007, materials["accent"], suit_root)
    utils.tube("ShoeStripe_" + prefix, [points["foot"] + Vector((side * 0.050, 0.0, 0.0)), points["toe"] + Vector((side * 0.050, 0.0, 0.0))], 0.005, materials["accent"], suit_root)

# Normalize the seated model around the hip root and align the hands to the car wheel.
scale = 0.95 if female else 0.90
normalization = utils.empty("Driver" + label)
normalization.scale = (scale, scale, scale)
normalization.location = -hips * scale + Vector((0.0, 0.06, 0.01))
apply_source_metadata(normalization)
for obj in list(scene.objects):
    if obj != normalization and obj.parent is None:
        obj.parent = normalization
bpy.context.view_layer.update()

# Evaluate the posed meshes and garment geometry, then remove the rig for efficient gaming.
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
    bpy.data.objects.remove(obj, do_unlink=True)

joined = utils.join_objects(static_objects, "Driver" + label + "Mesh")
root = utils.empty("Driver" + label)
apply_source_metadata(root)
joined.parent = root
bpy.context.view_layer.objects.active = joined
joined.select_set(True)
bpy.ops.object.material_slot_remove_unused()
bpy.data.orphans_purge(do_recursive=True)

bpy.context.view_layer.update()
points = [joined.matrix_world @ Vector(corner) for corner in joined.bound_box]
minimum = Vector(tuple(min(point[index] for point in points) for index in range(3)))
maximum = Vector(tuple(max(point[index] for point in points) for index in range(3)))
print("FINAL_BOUNDS", tuple(minimum), tuple(maximum))
print("FINAL_MESH", len(joined.data.vertices), len(joined.data.polygons), "materials", len(joined.data.materials))

bpy.ops.wm.save_as_mainfile(filepath=args.output + ".blend", compress=True)
bpy.ops.object.select_all(action="DESELECT")
root.select_set(True)
joined.select_set(True)
bpy.context.view_layer.objects.active = root
bpy.ops.export_scene.gltf(
    filepath=args.output + ".glb",
    export_format="GLB",
    use_selection=True,
    export_apply=True,
    export_extras=True,
    export_yup=True,
    export_animations=False,
    export_cameras=False,
    export_lights=False,
)
print("DETAILED_GLB_EXPORTED", args.output + ".glb", os.path.getsize(args.output + ".glb"))

# Render a verification view with the existing steering-wheel position.
center = (minimum + maximum) * 0.5
height = maximum.z - minimum.z
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.threads_mode = "FIXED"
scene.render.threads = 4
scene.render.image_settings.file_format = "PNG"
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = "AgX"
world = bpy.data.worlds.new("Detailed Driver World")
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.20, 0.24, 0.30, 1.0)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.5
scene.world = world


def point_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


for name, location, energy, size in (
    ("Key", (1.5, 3.0, 3.5), 220.0, 2.5),
    ("Fill", (-2.0, 1.0, 2.0), 140.0, 2.0),
    ("Rim", (0.0, -2.0, 2.5), 180.0, 2.0),
):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = energy
    data.shape = "DISK"
    data.size = size
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = location
    point_at(obj, center)

utils.torus("PreviewSteeringWheel", (0.0, 0.35, 0.23), 0.135, 0.015, materials["dark"], None, axis=(0.0, 1.0, -0.30))
camera_data = bpy.data.cameras.new("Detailed Driver Camera")
camera = bpy.data.objects.new("Detailed Driver Camera", camera_data)
scene.collection.objects.link(camera)
camera_data.type = "ORTHO"
scene.camera = camera
face_target = Vector((center.x, center.y, maximum.z - height * 0.18))
for suffix, target, offset, ortho, resolution in (
    ("full", center, Vector((2.0, 4.0, 1.0)), max(height * 1.25, 1.0), (900, 900)),
    ("face", face_target, Vector((0.8, 3.0, 0.25)), height * 0.43, (700, 700)),
):
    camera.location = target + offset
    camera_data.ortho_scale = ortho
    point_at(camera, target)
    scene.render.resolution_x = resolution[0]
    scene.render.resolution_y = resolution[1]
    scene.render.filepath = args.output + "_" + suffix + ".png"
    bpy.ops.render.render(write_still=True)
    print("RENDERED", scene.render.filepath)

print("DETAILED_DRIVER_COMPLETE")
