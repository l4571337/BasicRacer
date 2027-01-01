"""Build a separate skinned Story Mode waitress with an invitation-idle loop.

Input is the editable *_rigged.blend produced by build_waitress_menu.py from the
exact reviewed waitress VRM. The approved static menu GLB and seated racing GLB
are read/protected but never overwritten. Run with Blender 5.x, for example:

  flatpak run --filesystem=/tmp/vrm-research/waitress-menu-v4 \
    --filesystem=/tmp/story-waitress --filesystem="$PWD" \
    org.blender.Blender --background --factory-startup --python-exit-code 1 \
    --python tools/build_story_waitress.py -- \
    --model /tmp/vrm-research/waitress-menu-v4/driver_female_menu_rigged.blend \
    --reference assets/models/driver_female_menu.glb \
    --output /tmp/story-waitress/driver_female_story

The output base receives .glb, an editable .blend, and verification renders.
Only the new story GLB should be copied into assets/models after validation.
"""

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import struct
import sys

import bpy
from mathutils import Matrix, Vector

FPS = 24
FRAME_START = 1
FRAME_END = 145  # 144 intervals = exactly 6 seconds; endpoint equals frame 1.
ACTION_NAME = "Invitation_Idle"
MENU_SHA256 = "948599fa403fac633267b1b5fbe3c55632c3412bcaf03bf6c3e6cd8052723937"
SEATED_SHA256 = "ce9efdff870f3e8d4d1a21f7d8221f534c5df6e1dc13c6c178c88eb62a8c243c"
ANIMATED_BONES = (
    "J_Bip_C_Spine",
    "J_Bip_C_Chest",
    "J_Bip_C_Neck",
    "J_Bip_C_Head",
    "J_Bip_R_UpperArm",
    "J_Bip_R_LowerArm",
)
KEY_FRAMES = (1, 19, 37, 55, 73, 91, 109, 127, 145)

parser = argparse.ArgumentParser()
parser.add_argument("--model", required=True, type=Path, help="Editable standing *_rigged.blend")
parser.add_argument("--reference", required=True, type=Path, help="Approved static menu GLB")
parser.add_argument("--output", required=True, type=Path, help="Output base, without .glb")
parser.add_argument("--skip-renders", action="store_true")
args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])

repo = Path(__file__).resolve().parents[1]
reference_path = args.reference.resolve()
seated_path = (repo / "assets/models/driver_female.glb").resolve()
menu_path = (repo / "assets/models/driver_female_menu.glb").resolve()
glb_path = Path(str(args.output) + ".glb").resolve()
blend_path = Path(str(args.output) + ".blend").resolve()
for protected in (reference_path, seated_path, menu_path):
    if glb_path == protected or blend_path == protected:
        raise RuntimeError("Refusing to overwrite an approved driver asset: " + str(protected))
if reference_path != menu_path:
    raise RuntimeError("Reference must be the approved assets/models/driver_female_menu.glb")


def sha256(path):
    digest = hashlib.sha256()
    with Path(path).open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def require_hash(path, expected):
    actual = sha256(path)
    if actual != expected:
        raise RuntimeError("Unexpected protected asset hash for %s: %s" % (path, actual))
    print("PROTECTED_HASH_OK", path, actual)


require_hash(menu_path, MENU_SHA256)
require_hash(seated_path, SEATED_SHA256)
args.output.parent.mkdir(parents=True, exist_ok=True)


def read_glb(path):
    data = Path(path).read_bytes()
    magic, version, total = struct.unpack_from("<III", data, 0)
    if magic != 0x46546C67 or version != 2 or total != len(data):
        raise RuntimeError("Invalid GLB header: " + str(path))
    json_length, json_type = struct.unpack_from("<II", data, 12)
    if json_type != 0x4E4F534A:
        raise RuntimeError("Missing GLB JSON chunk: " + str(path))
    document = json.loads(data[20:20 + json_length])
    binary = data[20 + json_length:]
    return document, binary


def write_glb_json(path, document, binary):
    json_bytes = json.dumps(document, separators=(",", ":")).encode("utf-8")
    json_bytes += b" " * ((-len(json_bytes)) % 4)
    total = 12 + 8 + len(json_bytes) + len(binary)
    header = struct.pack("<III", 0x46546C67, 2, total)
    Path(path).write_bytes(
        header + struct.pack("<II", len(json_bytes), 0x4E4F534A) + json_bytes + binary
    )


def binary_chunk_bytes(binary):
    if not binary:
        return b""
    length, kind = struct.unpack_from("<II", binary, 0)
    if kind != 0x004E4942 or length + 8 != len(binary):
        raise RuntimeError("Invalid GLB binary chunk")
    return binary[8:]


reference_document, _ = read_glb(reference_path)
reference_materials = {}
for material in reference_document.get("materials", []):
    reference_materials[material.get("name", "")] = material

bpy.ops.wm.open_mainfile(filepath=str(args.model.resolve()))
scene = bpy.context.scene
armature = next((obj for obj in scene.objects if obj.type == "ARMATURE"), None)
if armature is None or len(armature.data.bones) != 111:
    raise RuntimeError("The exact 111-bone standing waitress rig is required")
for name in ANIMATED_BONES:
    if name not in armature.pose.bones:
        raise RuntimeError("Missing required bone: " + name)
for object_name in ("Face", "Body", "Hair001"):
    obj = scene.objects.get(object_name)
    if obj is None or obj.type != "MESH" or not any(m.type == "ARMATURE" for m in obj.modifiers):
        raise RuntimeError("Missing skinned mesh: " + object_name)
root = scene.objects.get("WaitressMenu")
if root is None or root.type != "EMPTY":
    raise RuntimeError("Missing WaitressMenu metadata root")
if int(root.get("adult_age", 0)) != 21:
    raise RuntimeError("Approved adult metadata is missing")

# Put the previously separate metadata root and armature into one clean export
# hierarchy without changing world transforms.
world = armature.matrix_world.copy()
armature.parent = root
armature.matrix_world = world
root.name = "WaitressStory"
root["pose"] = "standing_menu"
root["story_asset"] = True
root["story_animation"] = ACTION_NAME
root["story_loop_seconds"] = 6.0
root["body_detail"] = "Approved standing pose; full-resolution PBR; rigged story variant"

scene.render.fps = FPS
scene.frame_start = FRAME_START
scene.frame_end = FRAME_END
scene.frame_set(FRAME_START)
bpy.context.view_layer.update()

# Snapshot the complete approved standing pose. Restoring matrix_basis for every
# bone at each key prevents cumulative drift and preserves unanimated fingers,
# legs, hair, and the left arm exactly.
baseline_basis = {bone.name: bone.matrix_basis.copy() for bone in armature.pose.bones}
baseline_matrix = {bone.name: bone.matrix.copy() for bone in armature.pose.bones}
for bone in armature.pose.bones:
    bone.rotation_mode = "QUATERNION"


def restore_standing_pose():
    for bone in armature.pose.bones:
        bone.matrix_basis = baseline_basis[bone.name]
    bpy.context.view_layer.update()


def rotate_world(bone_name, rotation):
    bone = armature.pose.bones[bone_name]
    matrix = bone.matrix.copy()
    head = matrix.translation.copy()
    bone.matrix = Matrix.Translation(head) @ rotation @ Matrix.Translation(-head) @ matrix
    bpy.context.view_layer.update()


def baseline_direction(bone_name, child_name):
    bone = armature.pose.bones[bone_name]
    child = armature.pose.bones.get(child_name)
    start = baseline_matrix[bone_name].translation
    end = baseline_matrix[child_name].translation if child else baseline_matrix[bone_name].translation + (
        baseline_matrix[bone_name].to_3x3() @ Vector((0.0, bone.bone.length, 0.0))
    )
    return (end - start).normalized()


def rotate_joint(bone_name, child_name, direction):
    """Aim a joint's child in armature space, preserving its current head."""
    pose_bone = armature.pose.bones[bone_name]
    child = armature.pose.bones.get(child_name)
    rest_head = pose_bone.bone.head_local.copy()
    rest_child = child.bone.head_local.copy() if child else pose_bone.bone.tail_local.copy()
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
    endpoint = child.head if child else pose_bone.tail
    error = (endpoint - target).length
    if error > 0.001:
        raise RuntimeError("Story joint %s missed target by %f" % (bone_name, error))


REST_DIRECTIONS = {
    "J_Bip_R_UpperArm": baseline_direction("J_Bip_R_UpperArm", "J_Bip_R_LowerArm"),
    "J_Bip_R_LowerArm": baseline_direction("J_Bip_R_LowerArm", "J_Bip_R_Hand"),
}
REACH_DIRECTIONS = {
    "J_Bip_R_UpperArm": Vector((0.62, 0.28, -0.732)).normalized(),
    "J_Bip_R_LowerArm": Vector((0.32, 0.80, -0.50)).normalized(),
}
JOIN_CHILD = {
    "J_Bip_R_UpperArm": "J_Bip_R_LowerArm",
    "J_Bip_R_LowerArm": "J_Bip_R_Hand",
}


def reach_amount(frame):
    # Smooth offer toward the note, a short hold, then a relaxed return.
    keys = ((1, 0.0), (19, 0.0), (37, 0.35), (55, 0.85), (73, 1.0),
            (91, 0.85), (109, 0.35), (127, 0.0), (145, 0.0))
    for (left_frame, left), (right_frame, right) in zip(keys, keys[1:]):
        if left_frame <= frame <= right_frame:
            t = (frame - left_frame) / float(right_frame - left_frame)
            t = t * t * (3.0 - 2.0 * t)
            return left + (right - left) * t
    return 0.0


armature.animation_data_create()
action = bpy.data.actions.new(ACTION_NAME)
armature.animation_data.action = action

for frame in KEY_FRAMES:
    scene.frame_set(frame)
    restore_standing_pose()
    phase = 2.0 * math.pi * (frame - 1) / 144.0
    breath = math.sin(phase * 2.0)
    sway = math.sin(phase)
    reach = reach_amount(frame)

    rotate_world("J_Bip_C_Spine", Matrix.Rotation(math.radians(0.45) * breath, 4, "X")
                 @ Matrix.Rotation(math.radians(0.30) * sway, 4, "Y"))
    rotate_world("J_Bip_C_Chest", Matrix.Rotation(math.radians(0.60) * breath, 4, "X"))
    rotate_world("J_Bip_C_Neck", Matrix.Rotation(math.radians(-1.0) * reach, 4, "Z"))
    rotate_world(
        "J_Bip_C_Head",
        Matrix.Rotation(math.radians(-3.0) * reach, 4, "Z")
        @ Matrix.Rotation(math.radians(-1.1) * (0.5 + 0.5 * math.sin(phase * 2.0 - 0.4)), 4, "X"),
    )

    if reach > 0.0:
        for bone_name in ("J_Bip_R_UpperArm", "J_Bip_R_LowerArm"):
            direction = REST_DIRECTIONS[bone_name].lerp(REACH_DIRECTIONS[bone_name], reach).normalized()
            rotate_joint(bone_name, JOIN_CHILD[bone_name], direction)

    for name in ANIMATED_BONES:
        bone = armature.pose.bones[name]
        bone.keyframe_insert(data_path="rotation_quaternion", frame=frame, group=name)
        bone.keyframe_insert(data_path="location", frame=frame, group=name)
        bone.keyframe_insert(data_path="scale", frame=frame, group=name)
    hand = armature.pose.bones["J_Bip_R_Hand"].head
    print("STORY_KEY", frame, "reach", round(reach, 4), "hand", tuple(round(v, 5) for v in hand))

# Verify exact loop endpoints and a meaningful but conservative reach envelope.
scene.frame_set(FRAME_START)
bpy.context.view_layer.update()
loop_start = {name: armature.pose.bones[name].matrix.copy() for name in ANIMATED_BONES}
start_hand = armature.pose.bones["J_Bip_R_Hand"].head.copy()
scene.frame_set(73)
bpy.context.view_layer.update()
reach_hand = armature.pose.bones["J_Bip_R_Hand"].head.copy()
reach_distance = (reach_hand - start_hand).length
if not 0.15 <= reach_distance <= 0.30:
    raise RuntimeError("Unexpected story reach distance: %f" % reach_distance)
scene.frame_set(FRAME_END)
bpy.context.view_layer.update()
loop_error = 0.0
for name in ANIMATED_BONES:
    a = loop_start[name]
    b = armature.pose.bones[name].matrix
    for row in range(4):
        for column in range(4):
            loop_error = max(loop_error, abs(a[row][column] - b[row][column]))
if loop_error > 0.0001:
    raise RuntimeError("Story loop endpoints differ: %f" % loop_error)
print("STORY_LOOP_OK error", loop_error, "reach_distance", reach_distance)

# Sample evaluated bounds to catch exploded skinning or extreme deformation.
for frame in (1, 37, 55, 73, 91, 109, 145):
    scene.frame_set(frame)
    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    minimum = Vector((float("inf"),) * 3)
    maximum = Vector((float("-inf"),) * 3)
    for object_name in ("Face", "Body", "Hair001"):
        obj = scene.objects[object_name].evaluated_get(depsgraph)
        for corner in obj.bound_box:
            point = obj.matrix_world @ Vector(corner)
            for axis in range(3):
                minimum[axis] = min(minimum[axis], point[axis])
                maximum[axis] = max(maximum[axis], point[axis])
    size = maximum - minimum
    if not all(math.isfinite(v) for v in (*minimum, *maximum)):
        raise RuntimeError("Non-finite story bounds at frame %d" % frame)
    if not 1.30 <= size.z <= 1.80 or size.x > 1.20 or size.y > 1.0:
        raise RuntimeError("Unexpected story bounds at frame %d: %s" % (frame, tuple(size)))
    print("STORY_BOUNDS", frame, "min", tuple(minimum), "max", tuple(maximum), "size", tuple(size))

scene.frame_set(FRAME_START)
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(blend_path), compress=True)

# Export only the model hierarchy, with embedded textures and every skin track.
bpy.ops.object.select_all(action="DESELECT")


def select_hierarchy(obj):
    obj.select_set(True)
    for child in obj.children:
        select_hierarchy(child)


select_hierarchy(root)
bpy.context.view_layer.objects.active = root
bpy.ops.export_scene.gltf(
    filepath=str(glb_path),
    export_format="GLB",
    use_selection=True,
    export_apply=True,
    export_extras=True,
    export_yup=True,
    export_animations=True,
    export_animation_mode="ACTIONS",
    export_frame_range=True,
    export_frame_step=1,
    export_force_sampling=True,
    export_bake_animation=True,
    export_anim_slide_to_zero=True,
    export_optimize_animation_size=False,
    export_optimize_animation_keep_anim_armature=True,
    export_anim_single_armature=True,
    export_current_frame=True,
    export_rest_position_armature=False,
    export_skins=True,
    export_all_influences=True,
    export_influence_nb=8,
    export_morph_animation=False,
    export_cameras=False,
    export_lights=False,
    export_texcoords=True,
    export_normals=True,
    export_tangents=True,
)

# Match the approved menu's alpha policy by material name. This avoids transparent
# BLEND sorting over the new PNG while leaving all texture image data untouched.
exported_document, exported_binary = read_glb(glb_path)
restored = []
for material in exported_document.get("materials", []):
    name = material.get("name", "")
    reference = reference_materials.get(name)
    if reference is None:
        base_name = name.rsplit(".", 1)[0] if "." in name else name
        reference = reference_materials.get(base_name)
    if reference is None:
        continue
    changed = False
    for key in ("alphaMode", "alphaCutoff"):
        if key in reference:
            if material.get(key) != reference[key]:
                material[key] = reference[key]
                changed = True
        elif key in material:
            del material[key]
            changed = True
    if changed:
        restored.append(name)
write_glb_json(glb_path, exported_document, exported_binary)
print("STORY_ALPHA_POLICY", restored)

# Structural and animation-channel validation on the actual exported GLB.
exported_document, exported_binary = read_glb(glb_path)
if not exported_document.get("skins"):
    raise RuntimeError("Story GLB has no skin")
if len(exported_document.get("animations", [])) != 1:
    raise RuntimeError("Story GLB must contain exactly one animation")
animation = exported_document["animations"][0]
if ACTION_NAME not in animation.get("name", ""):
    raise RuntimeError("Unexpected story animation name: " + animation.get("name", ""))
if exported_document.get("cameras"):
    raise RuntimeError("Story GLB unexpectedly contains cameras")
for image in exported_document.get("images", []):
    if "bufferView" not in image or image.get("uri"):
        raise RuntimeError("Story textures must be embedded: " + str(image))
for mesh in exported_document.get("meshes", []):
    for primitive in mesh.get("primitives", []):
        attributes = primitive.get("attributes", {})
        if "JOINTS_0" not in attributes or "WEIGHTS_0" not in attributes:
            raise RuntimeError("Unskinned primitive in story mesh: " + mesh.get("name", ""))

binary_data = binary_chunk_bytes(exported_binary)
COMPONENT_FORMATS = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
TYPE_COUNTS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def accessor_values(index):
    accessor = exported_document["accessors"][index]
    view = exported_document["bufferViews"][accessor["bufferView"]]
    fmt = COMPONENT_FORMATS[accessor["componentType"]]
    width = TYPE_COUNTS[accessor["type"]]
    component_size = struct.calcsize("<" + fmt)
    stride = view.get("byteStride", component_size * width)
    offset = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    values = []
    for item in range(accessor["count"]):
        values.append(struct.unpack_from("<" + fmt * width, binary_data, offset + item * stride))
    if accessor.get("normalized") and accessor["componentType"] != 5126:
        maximum = float((1 << (component_size * 8)) - 1)
        values = [tuple(component / maximum for component in row) for row in values]
    return values


max_time = 0.0
animated_nodes = set()
channel_count = 0
for channel in animation.get("channels", []):
    sampler = animation["samplers"][channel["sampler"]]
    times = accessor_values(sampler["input"])
    values = accessor_values(sampler["output"])
    if len(times) != len(values) or len(times) < 2:
        raise RuntimeError("Invalid story animation sampler")
    max_time = max(max_time, times[-1][0])
    target = channel["target"]
    node_index = target.get("node")
    if node_index is not None:
        animated_nodes.add(exported_document["nodes"][node_index].get("name", ""))
    first = values[0]
    last = values[-1]
    if target.get("path") == "rotation":
        dot = abs(sum(a * b for a, b in zip(first, last)))
        error = abs(1.0 - min(1.0, dot))
    else:
        error = max(abs(a - b) for a, b in zip(first, last))
    if error > 0.0002:
        raise RuntimeError("Non-looping exported channel at node %s path %s: %f" % (
            node_index, target.get("path"), error
        ))
    channel_count += 1
if abs(max_time - 6.0) > 0.0001:
    raise RuntimeError("Story animation is not exactly 6 seconds: %f" % max_time)
for name in ANIMATED_BONES:
    if name not in animated_nodes:
        raise RuntimeError("Exported animation is missing bone channel: " + name)
print("STORY_GLB_OK", "channels", channel_count, "duration", max_time,
      "skins", len(exported_document["skins"]), "nodes", len(animated_nodes),
      "meshes", len(exported_document.get("meshes", [])),
      "materials", len(exported_document.get("materials", [])),
      "images", len(exported_document.get("images", [])))

# Validate all exported influences, including the second joint/weight set produced
# by Body subdivision. Godot 4.8 imports these as 8-weight skinning.
max_influences = 0
skin_joint_count = len(exported_document["skins"][0]["joints"])
for mesh in exported_document.get("meshes", []):
    for primitive in mesh.get("primitives", []):
        attributes = primitive.get("attributes", {})
        joint_keys = sorted(key for key in attributes if key.startswith("JOINTS_"))
        weight_keys = sorted(key for key in attributes if key.startswith("WEIGHTS_"))
        if not joint_keys or len(joint_keys) != len(weight_keys):
            raise RuntimeError("Mismatched story joint/weight sets in " + mesh.get("name", ""))
        joint_sets = [accessor_values(attributes[key]) for key in joint_keys]
        weight_sets = [accessor_values(attributes[key]) for key in weight_keys]
        for joint_groups, weight_groups in zip(zip(*joint_sets), zip(*weight_sets)):
            joints = [value for group in joint_groups for value in group]
            weights = [value for group in weight_groups for value in group]
            if len(joints) != len(weights) or abs(sum(weights) - 1.0) > 0.0002:
                raise RuntimeError("Invalid story skin weights in " + mesh.get("name", ""))
            max_influences = max(max_influences, sum(weight > 0.000001 for weight in weights))
            for joint, weight in zip(joints, weights):
                if weight > 0.000001 and not 0 <= joint < skin_joint_count:
                    raise RuntimeError("Out-of-range story joint index in " + mesh.get("name", ""))
if max_influences != 7:
    raise RuntimeError("Subdivision influences were truncated; expected 7, got %d" % max_influences)
print("STORY_WEIGHTS_OK max_influences", max_influences)


def unit_quaternion(value):
    length = math.sqrt(sum(component * component for component in value))
    if length <= 0.0:
        raise RuntimeError("Zero-length story quaternion")
    return tuple(component / length for component in value)


def quaternion_dot(left, right):
    return sum(a * b for a, b in zip(left, right))


# Check the actual sampled export for default pose, constant tracks, quaternion
# hemisphere continuity, adjacent pops, and velocity continuity across the loop.
max_rotation_step = 0.0
max_boundary_mismatch = 0.0
deep_channels = 0
default_values = {
    "translation": (0.0, 0.0, 0.0),
    "rotation": (0.0, 0.0, 0.0, 1.0),
    "scale": (1.0, 1.0, 1.0),
}
for channel in animation.get("channels", []):
    sampler = animation["samplers"][channel["sampler"]]
    times = accessor_values(sampler["input"])
    values = accessor_values(sampler["output"])
    if len(times) != 145 or len(values) != 145:
        raise RuntimeError("Story channels must contain all 145 sampled endpoints")
    for index in range(1, len(times)):
        step = times[index][0] - times[index - 1][0]
        if abs(step - 1.0 / FPS) > 0.0001:
            raise RuntimeError("Story animation has a non-24fps sample step")
    target = channel["target"]
    path = target.get("path")
    if path not in default_values:
        raise RuntimeError("Unexpected story animation channel: " + str(path))
    node = exported_document["nodes"][target["node"]]
    node_name = node.get("name", "")
    first = values[0]
    default = node.get(path, default_values[path])
    if path == "rotation":
        default_error = abs(1.0 - min(1.0, abs(quaternion_dot(
            unit_quaternion(default), unit_quaternion(first)
        ))))
    else:
        default_error = max(abs(a - b) for a, b in zip(default, first))
    if default_error > 0.0002:
        raise RuntimeError("Raw story default differs from frame zero at %s/%s: %f" % (
            node_name, path, default_error
        ))

    if path == "rotation":
        quaternions = [unit_quaternion(value) for value in values]
        aligned = [quaternions[0]]
        for index in range(1, len(quaternions)):
            raw_dot = quaternion_dot(quaternions[index - 1], quaternions[index])
            if raw_dot < 0.0:
                raise RuntimeError("Story quaternion hemisphere flip at " + node_name)
            angle = math.degrees(2.0 * math.acos(min(1.0, abs(raw_dot))))
            max_rotation_step = max(max_rotation_step, angle)
            quaternion = quaternions[index]
            if quaternion_dot(aligned[-1], quaternion) < 0.0:
                quaternion = tuple(-component for component in quaternion)
            aligned.append(quaternion)
        variation = max(math.degrees(2.0 * math.acos(min(1.0, abs(quaternion_dot(
            quaternions[0], quaternion
        ))))) for quaternion in quaternions)
        if node_name not in ANIMATED_BONES and variation > 0.01:
            raise RuntimeError("Unexpected moving story bone: " + node_name)
        incoming = tuple(a - b for a, b in zip(aligned[-1], aligned[-2]))
        outgoing = tuple(a - b for a, b in zip(aligned[1], aligned[0]))
    else:
        dimensions = len(first)
        variation = max(
            max(row[axis] for row in values) - min(row[axis] for row in values)
            for axis in range(dimensions)
        )
        if path == "scale" and variation > 0.00001:
            raise RuntimeError("Story bone scale should remain constant: " + node_name)
        if node_name not in ANIMATED_BONES and variation > 0.00001:
            raise RuntimeError("Unexpected moving story node: " + node_name)
        incoming = tuple(a - b for a, b in zip(values[-1], values[-2]))
        outgoing = tuple(a - b for a, b in zip(values[1], values[0]))
    mismatch = math.sqrt(sum((a - b) ** 2 for a, b in zip(incoming, outgoing)))
    max_boundary_mismatch = max(max_boundary_mismatch, mismatch)
    if mismatch > 0.001:
        raise RuntimeError("Story loop velocity discontinuity at %s/%s: %f" % (
            node_name, path, mismatch
        ))
    deep_channels += 1
if deep_channels != 333:
    raise RuntimeError("Story export must preserve 111 bone TRS channels")
if max_rotation_step > 5.0:
    raise RuntimeError("Story animation has an adjacent-frame rotation pop")
print("STORY_DEEP_VALIDATION_OK", "channels", deep_channels,
      "max_rotation_step_deg", max_rotation_step,
      "max_loop_velocity_mismatch", max_boundary_mismatch)

require_hash(menu_path, MENU_SHA256)
require_hash(seated_path, SEATED_SHA256)

if not args.skip_renders:
    # Verification renders are deliberately outside the exported selection.
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 4
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "AgX"
    world_data = bpy.data.worlds.new("Story Verification World")
    world_data.use_nodes = True
    world_data.node_tree.nodes["Background"].inputs["Color"].default_value = (0.20, 0.24, 0.30, 1.0)
    world_data.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.45
    scene.world = world_data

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
        point_at(obj, Vector((0.0, 0.0, 0.85)))

    bpy.ops.mesh.primitive_plane_add(size=200.0, location=(0.0, 0.0, -0.006))
    ground = bpy.context.object
    ground.name = "Story Verification Ground"
    ground_material = bpy.data.materials.new("Story Verification Ground Material")
    ground_material.use_nodes = True
    ground_shader = ground_material.node_tree.nodes.get("Principled BSDF")
    ground_shader.inputs["Base Color"].default_value = (0.12, 0.17, 0.22, 1.0)
    ground_shader.inputs["Roughness"].default_value = 0.82
    ground.data.materials.append(ground_material)

    camera_data = bpy.data.cameras.new("Story Verification Camera")
    camera = bpy.data.objects.new("Story Verification Camera", camera_data)
    scene.collection.objects.link(camera)
    camera_data.type = "ORTHO"
    scene.camera = camera
    for frame in (1, 55, 73, 145):
        scene.frame_set(frame)
        target = Vector((0.0, 0.0, 0.82))
        camera.location = target + Vector((0.0, 4.2, 0.10))
        camera_data.ortho_scale = 1.72
        point_at(camera, target)
        scene.render.resolution_x = 480
        scene.render.resolution_y = 720
        scene.render.filepath = str(args.output) + "_frame_%04d.png" % frame
        bpy.ops.render.render(write_still=True)
        print("STORY_RENDERED", scene.render.filepath)
    scene.frame_set(73)
    target = Vector((0.0, 0.0, 1.34))
    camera.location = target + Vector((0.0, 3.0, 0.03))
    camera_data.ortho_scale = 0.64
    point_at(camera, target)
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.filepath = str(args.output) + "_face_0073.png"
    bpy.ops.render.render(write_still=True)
    print("STORY_RENDERED", scene.render.filepath)

print("STORY_BUILD_COMPLETE", str(glb_path), os.path.getsize(glb_path), sha256(glb_path))
