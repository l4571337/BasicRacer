"""Create the original Basic Racer car and driver models with Blender.

Run from the repository root:
    flatpak run --filesystem="$PWD" org.blender.Blender \
        --background --factory-startup --python-exit-code 1 \
        --python tools/create_models.py

To render PNG previews, also grant Flatpak access to the preview directory and
pass `-- --preview-dir /tmp/basic-racer-model-previews` after the script path.
The generated GLB files use meters, Blender +Y as the forward direction, and
Blender +Z as up. glTF export converts these to Godot -Z forward and +Y up.
"""

import argparse
import math
import os
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector


REPOSITORY_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_OUTPUT_DIR = os.path.join(REPOSITORY_ROOT, "assets", "models")
TAU = math.tau


def rgb(hex_color):
    """Convert an sRGB hex color to Blender/glTF's linear color space."""
    value = hex_color.lstrip("#")
    channels = [int(value[index:index + 2], 16) / 255.0 for index in (0, 2, 4)]
    return tuple(
        channel / 12.92 if channel <= 0.04045 else pow((channel + 0.055) / 1.055, 2.4)
        for channel in channels
    )


def scaled_color(color, factor):
    return tuple(min(1.0, channel * factor) for channel in color)


def material(name, color, metallic=0.0, roughness=0.5, alpha=1.0, emission=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    rgba = (*color[:3], alpha)
    mat.diffuse_color = rgba
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = rgba
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Alpha"].default_value = alpha
    if emission > 0.0:
        shader.inputs["Emission Color"].default_value = (*color[:3], 1.0)
        shader.inputs["Emission Strength"].default_value = emission
    if alpha < 1.0:
        try:
            mat.surface_render_method = "DITHERED"
        except (AttributeError, TypeError):
            pass
        mat.use_backface_culling = False
    return mat


def reset_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.lights):
        for block in list(datablocks):
            if block.users == 0:
                datablocks.remove(block)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat)


def finish_object(obj, name, mat=None, parent=None):
    obj.name = name
    if parent is not None:
        obj.parent = parent
    if mat is not None and hasattr(obj.data, "materials"):
        obj.data.materials.append(mat)
    return obj


def empty(name, location=(0.0, 0.0, 0.0), parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = location
    obj.parent = parent
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = 0.15
    return obj


def mesh_object(name, vertices, faces, mat, parent=None, smooth=True, subdivision=0):
    mesh = bpy.data.meshes.new(name + "Mesh")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = parent
    if mat is not None:
        mesh.materials.append(mat)
    for polygon in mesh.polygons:
        polygon.use_smooth = smooth
    if subdivision:
        modifier = obj.modifiers.new("Surface smoothing", "SUBSURF")
        modifier.levels = subdivision
        modifier.render_levels = subdivision
    return obj


def realize(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    if obj.type in {"CURVE", "FONT", "SURFACE"}:
        bpy.ops.object.convert(target="MESH")
    elif obj.type == "MESH":
        for modifier in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=modifier.name)
    return bpy.context.object


def join_objects(objects, name, parent=None):
    realized = [realize(obj) for obj in objects if obj is not None]
    if not realized:
        raise RuntimeError("No objects supplied for " + name)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in realized:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = realized[0]
    bpy.ops.object.join()
    joined = bpy.context.object
    joined.name = name
    if parent is not None:
        joined.parent = parent
    # Bake the active component's local transform into the joined vertices.
    # This keeps the model origin at its parent instead of at an arbitrary part.
    local_transform = joined.matrix_basis.copy()
    joined.data.transform(local_transform)
    joined.matrix_basis = Matrix.Identity(4)
    joined.data.update()
    return joined


def cube(name, dimensions, location, mat, parent=None, bevel=0.02, rotation=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.object
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if rotation is not None:
        obj.rotation_euler = rotation
    finish_object(obj, name, mat, parent)
    if bevel > 0.0:
        modifier = obj.modifiers.new("Soft manufactured edges", "BEVEL")
        modifier.width = bevel
        modifier.segments = 3
        modifier.harden_normals = True
        normal = obj.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
        normal.keep_sharp = True
        normal.weight = 40
    return obj


def sphere(name, location, scale, mat, parent=None, segments=32, rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=segments,
        ring_count=rings,
        radius=1.0,
        location=location,
    )
    obj = bpy.context.object
    obj.scale = scale
    finish_object(obj, name, mat, parent)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    return obj


def cylinder_between(name, start, end, radius, mat, parent=None, radius_end=None, vertices=24):
    start_vector = Vector(start)
    end_vector = Vector(end)
    direction = end_vector - start_vector
    length = direction.length
    if length < 0.00001:
        raise ValueError("Cylinder endpoints must differ: " + name)
    if radius_end is None:
        radius_end = radius
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices,
        radius1=radius,
        radius2=radius_end,
        depth=length,
        location=(start_vector + end_vector) * 0.5,
    )
    obj = bpy.context.object
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector((0.0, 0.0, 1.0)).rotation_difference(direction.normalized())
    finish_object(obj, name, mat, parent)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    bevel = obj.modifiers.new("Edge glints", "BEVEL")
    bevel.width = min(0.008, radius * 0.18)
    bevel.segments = 2
    return obj


def torus(name, location, major_radius, minor_radius, mat, parent=None, axis=(0.0, 0.0, 1.0), scale=None):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=48,
        minor_segments=12,
        location=location,
        major_radius=major_radius,
        minor_radius=minor_radius,
    )
    obj = bpy.context.object
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = Vector((0.0, 0.0, 1.0)).rotation_difference(Vector(axis).normalized())
    if scale is not None:
        obj.scale = scale
    finish_object(obj, name, mat, parent)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    return obj


def tube(name, points, radius, mat, parent=None, cyclic=False):
    curve = bpy.data.curves.new(name + "Curve", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 16
    curve.bevel_depth = radius
    curve.bevel_resolution = 3
    curve.use_fill_caps = True
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    for point, coordinate in zip(spline.bezier_points, points):
        point.co = coordinate
        point.handle_left_type = "AUTO"
        point.handle_right_type = "AUTO"
    spline.use_cyclic_u = cyclic
    obj = bpy.data.objects.new(name, curve)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = parent
    curve.materials.append(mat)
    return obj


def text_object(name, body, location, size, mat, parent=None, rotation=None):
    curve = bpy.data.curves.new(name + "Font", "FONT")
    curve.body = body
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.size = size
    curve.extrude = 0.0008
    curve.bevel_depth = 0.0003
    curve.bevel_resolution = 1
    obj = bpy.data.objects.new(name, curve)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = location
    if rotation is not None:
        obj.rotation_euler = rotation
    obj.parent = parent
    curve.materials.append(mat)
    return obj


def front_text_rotation():
    # Text local X/Y/Z maps to world -X/+Z/+Y: readable from the front (+Y).
    return Matrix((
        (-1.0, 0.0, 0.0),
        (0.0, 0.0, 1.0),
        (0.0, 1.0, 0.0),
    )).to_euler()


def loft_y(name, sections, mat, parent=None, sides=24, subdivision=2):
    # Sections: (y, center_x, half_width, center_z, half_height).
    vertices = []
    for y, center_x, half_width, center_z, half_height in sections:
        for index in range(sides):
            angle = TAU * index / sides
            vertices.append((
                center_x + half_width * math.cos(angle),
                y,
                center_z + half_height * math.sin(angle),
            ))
    faces = []
    for section in range(len(sections) - 1):
        for index in range(sides):
            nxt = (index + 1) % sides
            a = section * sides + index
            b = section * sides + nxt
            c = (section + 1) * sides + nxt
            d = (section + 1) * sides + index
            faces.append((a, b, c, d))
    faces.append(tuple(reversed(range(sides))))
    faces.append(tuple((len(sections) - 1) * sides + index for index in range(sides)))
    return mesh_object(name, vertices, faces, mat, parent, subdivision=subdivision)


def loft_z(name, sections, mat, parent=None, sides=32, subdivision=2):
    # Sections: (z, half_width, half_depth, center_y).
    vertices = []
    for z, half_width, half_depth, center_y in sections:
        for index in range(sides):
            angle = TAU * index / sides
            vertices.append((
                half_width * math.cos(angle),
                center_y + half_depth * math.sin(angle),
                z,
            ))
    faces = []
    for section in range(len(sections) - 1):
        for index in range(sides):
            nxt = (index + 1) % sides
            a = section * sides + index
            b = section * sides + nxt
            c = (section + 1) * sides + nxt
            d = (section + 1) * sides + index
            faces.append((a, b, c, d))
    faces.append(tuple(reversed(range(sides))))
    faces.append(tuple((len(sections) - 1) * sides + index for index in range(sides)))
    return mesh_object(name, vertices, faces, mat, parent, subdivision=subdivision)


def tire_mesh(name, mat, parent):
    # Closed axial/radial cross-section, revolved around local X.
    profile = [
        (-0.170, 0.255), (-0.180, 0.340), (-0.140, 0.405),
        (-0.090, 0.430), (0.090, 0.430), (0.140, 0.405),
        (0.180, 0.340), (0.170, 0.255), (0.100, 0.235),
        (-0.100, 0.235),
    ]
    segments = 64
    vertices = []
    for axial, radius in profile:
        for index in range(segments):
            angle = TAU * index / segments
            vertices.append((axial, radius * math.cos(angle), radius * math.sin(angle)))
    faces = []
    rows = len(profile)
    for row in range(rows):
        next_row = (row + 1) % rows
        for index in range(segments):
            nxt = (index + 1) % segments
            faces.append((
                row * segments + index,
                row * segments + nxt,
                next_row * segments + nxt,
                next_row * segments + index,
            ))
    return mesh_object(name, vertices, faces, mat, parent)


def car_materials():
    return {
        "red": material("CarPaint_Vermilion", rgb("d94b3d"), 0.38, 0.24),
        "red_dark": material("CarPaint_DarkRed", rgb("9f2f2d"), 0.30, 0.30),
        "white": material("CarPaint_PearlWhite", rgb("f4f4f4"), 0.18, 0.26),
        "carbon": material("CarbonFiber", rgb("17191d"), 0.25, 0.34),
        "rubber": material("TireRubber", rgb("111217"), 0.0, 0.88),
        "tread": material("TireTread", rgb("24262b"), 0.0, 0.92),
        "silver": material("MachinedAluminum", rgb("d9e1e8"), 0.88, 0.20),
        "steel": material("BrakeSteel", rgb("59616b"), 0.82, 0.32),
        "glass": material("CockpitGlass", rgb("203b52"), 0.25, 0.12, alpha=0.30),
        "mirror": material("MirrorSilver", rgb("dceeff"), 0.95, 0.08),
        "headlight": material("HeadlightLED", rgb("fff3b0"), 0.1, 0.22, emission=3.0),
        "taillight": material("TaillightLED", rgb("ff3328"), 0.1, 0.25, emission=2.5),
        "seat": material("SeatFabric", rgb("242733"), 0.0, 0.92),
    }


def build_wheel(root, code, location, materials, front):
    pivot = empty("WheelPivot_" + code, location, root)
    pivot["steering_pivot"] = front
    wheel = empty("Wheel_" + code, (0.0, 0.0, 0.0), pivot)
    wheel["radius_m"] = 0.43
    side = 1.0 if code.endswith("R") else -1.0
    parts = [tire_mesh("Tire_" + code, materials["rubber"], wheel)]
    for axial in (-0.075, 0.0, 0.075):
        parts.append(torus(
            "TreadBand_" + code,
            (axial, 0.0, 0.0),
            0.428,
            0.004,
            materials["tread"],
            wheel,
            axis=(1.0, 0.0, 0.0),
        ))
    parts.append(cylinder_between(
        "RimBarrel_" + code,
        (-0.145, 0.0, 0.0),
        (0.145, 0.0, 0.0),
        0.235,
        materials["steel"],
        wheel,
        vertices=48,
    ))
    outer_x = side * 0.175
    parts.append(cylinder_between(
        "BrakeDisc_" + code,
        (outer_x - 0.012, 0.0, 0.0),
        (outer_x + 0.012, 0.0, 0.0),
        0.190,
        materials["silver"],
        wheel,
        vertices=48,
    ))
    parts.append(cube(
        "BrakeCaliper_" + code,
        (0.055, 0.095, 0.170),
        (side * 0.195, 0.125, 0.0),
        materials["red_dark"],
        wheel,
        bevel=0.018,
    ))
    parts.append(torus(
        "RimLip_" + code,
        (side * 0.190, 0.0, 0.0),
        0.232,
        0.017,
        materials["silver"],
        wheel,
        axis=(1.0, 0.0, 0.0),
    ))
    parts.append(cylinder_between(
        "WheelHub_" + code,
        (side * 0.160, 0.0, 0.0),
        (side * 0.225, 0.0, 0.0),
        0.058,
        materials["silver"],
        wheel,
        vertices=32,
    ))
    for index in range(10):
        angle = TAU * index / 10.0
        start = (side * 0.205, 0.050 * math.cos(angle), 0.050 * math.sin(angle))
        end_angle = angle + (0.10 if index % 2 == 0 else -0.10)
        end = (side * 0.205, 0.222 * math.cos(end_angle), 0.222 * math.sin(end_angle))
        parts.append(cylinder_between(
            "RimSpoke_%s_%02d" % (code, index),
            start,
            end,
            0.013,
            materials["silver"],
            wheel,
            vertices=12,
        ))
    parts.append(cylinder_between(
        "AxleNut_" + code,
        (side * 0.220, 0.0, 0.0),
        (side * 0.245, 0.0, 0.0),
        0.030,
        materials["red"],
        wheel,
        vertices=6,
    ))
    join_objects(parts, "WheelMesh_" + code, wheel)
    return pivot, wheel


def build_race_car():
    reset_scene()
    mat = car_materials()
    root = empty("RaceCar")
    root["forward_axis"] = "-Z after glTF export"
    root["units"] = "meters"
    parts = []

    parts.append(cube("CarbonFloor", (1.28, 3.90, 0.12), (0.0, 0.0, 0.28), mat["carbon"], root, 0.055))
    parts.append(loft_y("SculptedNose", [
        (2.38, 0.0, 0.075, 0.39, 0.055),
        (2.15, 0.0, 0.200, 0.41, 0.120),
        (1.70, 0.0, 0.300, 0.46, 0.180),
        (1.20, 0.0, 0.370, 0.50, 0.230),
        (0.72, 0.0, 0.460, 0.53, 0.250),
        (0.46, 0.0, 0.500, 0.50, 0.200),
    ], mat["red"], root))
    parts.append(loft_y("EngineCover", [
        (-0.48, 0.0, 0.430, 0.62, 0.280),
        (-0.75, 0.0, 0.400, 0.67, 0.360),
        (-1.15, 0.0, 0.320, 0.59, 0.300),
        (-1.60, 0.0, 0.200, 0.48, 0.180),
        (-1.78, 0.0, 0.090, 0.43, 0.080),
    ], mat["red"], root))
    parts.append(cube("CockpitTub", (0.96, 1.18, 0.26), (0.0, -0.02, 0.43), mat["red_dark"], root, 0.10))
    parts.append(cube("CockpitOpening", (0.77, 0.96, 0.08), (0.0, -0.03, 0.575), mat["seat"], root, 0.08))

    for side in (-1.0, 1.0):
        parts.append(loft_y("Sidepod_" + str(side), [
            (0.62, side * 0.620, 0.190, 0.50, 0.150),
            (0.34, side * 0.630, 0.300, 0.52, 0.230),
            (-0.52, side * 0.630, 0.300, 0.52, 0.240),
            (-1.18, side * 0.560, 0.180, 0.45, 0.150),
        ], mat["red"], root))
        parts.append(cube("SidepodInlet_" + str(side), (0.360, 0.035, 0.250), (side * 0.630, 0.635, 0.530), mat["carbon"], root, 0.035))
        parts.append(cube("SidepodStripe_" + str(side), (0.018, 1.150, 0.055), (side * 0.922, -0.300, 0.610), mat["white"], root, 0.008))
        parts.append(cube("FloorEdge_" + str(side), (0.160, 2.550, 0.055), (side * 0.780, -0.100, 0.270), mat["white"], root, 0.015))

    # Seat, dashboard, steering wheel, and a transparent windscreen.
    parts.append(cube("SeatBase", (0.48, 0.50, 0.12), (0.0, -0.10, 0.610), mat["seat"], root, 0.045))
    parts.append(cube("SeatBack", (0.48, 0.14, 0.58), (0.0, -0.360, 0.860), mat["seat"], root, 0.055, rotation=(math.radians(-10.0), 0.0, 0.0)))
    parts.append(cube("Headrest", (0.46, 0.20, 0.24), (0.0, -0.400, 1.120), mat["red_dark"], root, 0.065))
    parts.append(cube("Dashboard", (0.720, 0.200, 0.160), (0.0, 0.380, 0.740), mat["carbon"], root, 0.035))
    parts.append(torus("SteeringWheel", (0.0, 0.300, 0.950), 0.135, 0.018, mat["carbon"], root, axis=(0.0, 1.0, -0.30)))
    parts.append(cube("SteeringHub", (0.090, 0.045, 0.070), (0.0, 0.300, 0.950), mat["silver"], root, 0.015))
    for side in (-1.0, 1.0):
        parts.append(cylinder_between("SteeringSpoke_" + str(side), (0.0, 0.300, 0.950), (side * 0.115, 0.300, 0.950), 0.012, mat["silver"], root, vertices=12))
    parts.append(cube("DashboardDisplay", (0.220, 0.018, 0.080), (0.0, 0.485, 0.790), mat["headlight"], root, 0.010))

    windscreen_vertices = [
        (-0.36, 0.440, 0.820), (0.36, 0.440, 0.820),
        (-0.31, 0.520, 1.080), (0.31, 0.520, 1.080),
        (0.0, 0.550, 1.100),
    ]
    windscreen_faces = [(0, 1, 3, 2), (2, 3, 4)]
    windscreen = mesh_object("Windscreen", windscreen_vertices, windscreen_faces, mat["glass"], root)
    solid = windscreen.modifiers.new("Laminated glass", "SOLIDIFY")
    solid.thickness = 0.008
    parts.append(windscreen)

    halo_points = []
    for index in range(12):
        angle = TAU * index / 12.0
        halo_points.append((0.480 * math.cos(angle), 0.020 + 0.550 * math.sin(angle), 1.255))
    parts.append(tube("HaloRing", halo_points, 0.038, mat["carbon"], root, cyclic=True))
    parts.append(cylinder_between("HaloFrontStrut", (0.0, 0.570, 0.720), (0.0, 0.570, 1.255), 0.034, mat["carbon"], root))
    for side in (-1.0, 1.0):
        parts.append(cylinder_between("HaloRearSupport_" + str(side), (side * 0.440, -0.400, 0.680), (side * 0.480, -0.400, 1.255), 0.032, mat["carbon"], root))
        parts.append(cylinder_between("MirrorStem_" + str(side), (side * 0.430, 0.260, 0.760), (side * 0.600, 0.380, 1.040), 0.018, mat["carbon"], root))
        parts.append(cube("MirrorHousing_" + str(side), (0.200, 0.130, 0.105), (side * 0.610, 0.390, 1.050), mat["red"], root, 0.035))
        parts.append(cube("MirrorGlass_" + str(side), (0.155, 0.012, 0.070), (side * 0.610, 0.318, 1.050), mat["mirror"], root, 0.015))

    # Airbox and engine details.
    parts.append(sphere("Airbox", (0.0, -0.640, 1.130), (0.160, 0.280, 0.220), mat["red"], root))
    parts.append(sphere("AirboxInlet", (0.0, -0.385, 1.180), (0.105, 0.025, 0.110), mat["carbon"], root))
    for side in (-1.0, 1.0):
        parts.append(cylinder_between("Exhaust_" + str(side), (side * 0.130, -1.500, 0.520), (side * 0.130, -1.850, 0.520), 0.045, mat["steel"], root, vertices=24))

    # Multi-element front wing.
    parts.append(cube("FrontWingMain", (2.250, 0.520, 0.060), (0.0, 2.150, 0.240), mat["carbon"], root, 0.025, rotation=(math.radians(-5.0), 0.0, 0.0)))
    parts.append(cube("FrontWingFlap", (2.150, 0.220, 0.045), (0.0, 2.300, 0.310), mat["red"], root, 0.018, rotation=(math.radians(-12.0), 0.0, 0.0)))
    for side in (-1.0, 1.0):
        parts.append(cube("FrontWingEndplate_" + str(side), (0.060, 0.620, 0.280), (side * 1.125, 2.180, 0.340), mat["red"], root, 0.025))
        parts.append(cube("FrontWingEndplateStripe_" + str(side), (0.065, 0.400, 0.045), (side * 1.125, 2.180, 0.430), mat["white"], root, 0.008))

    # Rear wing, beam wing, and endplates.
    for side in (-1.0, 1.0):
        parts.append(cylinder_between("RearWingSupport_" + str(side), (side * 0.300, -1.550, 0.700), (side * 0.300, -1.900, 1.360), 0.035, mat["carbon"], root))
        parts.append(cube("RearWingEndplate_" + str(side), (0.060, 0.580, 0.400), (side * 1.030, -1.950, 1.320), mat["red"], root, 0.030))
        parts.append(cube("RearWingStripe_" + str(side), (0.065, 0.420, 0.060), (side * 1.030, -1.950, 1.420), mat["white"], root, 0.010))
    parts.append(cube("RearWingMain", (2.050, 0.480, 0.075), (0.0, -1.950, 1.390), mat["carbon"], root, 0.025, rotation=(math.radians(7.0), 0.0, 0.0)))
    parts.append(cube("RearWingFlap", (1.980, 0.200, 0.045), (0.0, -2.130, 1.470), mat["red"], root, 0.018, rotation=(math.radians(14.0), 0.0, 0.0)))
    parts.append(cube("BeamWing", (1.400, 0.260, 0.045), (0.0, -1.780, 0.650), mat["carbon"], root, 0.015))

    # Suspension wishbones and track rods.
    for side in (-1.0, 1.0):
        for y in (-1.350, 1.350):
            for z in (0.340, 0.610):
                parts.append(cylinder_between("Wishbone_%s_%s_%s" % (side, y, z), (side * 0.330, y - 0.260, z), (side * 0.920, y, 0.470), 0.022, mat["carbon"], root, vertices=16))
                parts.append(cylinder_between("WishboneRear_%s_%s_%s" % (side, y, z), (side * 0.330, y + 0.260, z), (side * 0.920, y, 0.470), 0.022, mat["carbon"], root, vertices=16))
            parts.append(cylinder_between("TrackRod_%s_%s" % (side, y), (side * 0.400, y + 0.150, 0.580), (side * 0.900, y, 0.580), 0.016, mat["silver"], root, vertices=12))

    # Lights and livery geometry.
    for side in (-1.0, 1.0):
        parts.append(cube("Headlight_" + str(side), (0.120, 0.180, 0.035), (side * 0.220, 1.850, 0.610), mat["headlight"], root, 0.015))
    parts.append(cube("RainLight", (0.180, 0.035, 0.100), (0.0, -1.790, 0.650), mat["taillight"], root, 0.015))
    for side in (-1.0, 1.0):
        parts.append(cube("NoseStripe_" + str(side), (0.055, 1.500, 0.018), (side * 0.140, 1.350, 0.725), mat["white"], root, 0.008))
    parts.append(text_object("NoseNumber", "07", (0.0, 1.150, 0.745), 0.300, mat["white"], root))
    parts.append(text_object("RearWingName", "APEX", (0.0, -2.130, 1.525), 0.130, mat["white"], root, rotation=(math.radians(14.0), 0.0, 0.0)))

    join_objects(parts, "RaceCarBody", root)
    for code, location, front in (
        ("FL", (-1.020, 1.350, 0.430), True),
        ("FR", (1.020, 1.350, 0.430), True),
        ("RL", (-1.020, -1.350, 0.430), False),
        ("RR", (1.020, -1.350, 0.430), False),
    ):
        build_wheel(root, code, location, mat, front)
    return root


def avatar_materials(female):
    skin = rgb("f4d2b8" if female else "f2c9a5")
    suit = rgb("2f6fb3" if female else "d94b3d")
    accent = rgb("f2c14e" if female else "f4f4f4")
    hair = rgb("6a3d8f" if female else "202b45")
    eye = rgb("8f5fbf" if female else "4f8fdf")
    return {
        "skin": material("Avatar_Skin", skin, 0.0, 0.72),
        "skin_shadow": material("Avatar_SkinShadow", scaled_color(skin, 0.82), 0.0, 0.78),
        "blush": material("Avatar_Blush", rgb("e8a9a4"), 0.0, 0.80),
        "suit": material("Avatar_RacingSuit", suit, 0.08, 0.58),
        "suit_dark": material("Avatar_SuitPanels", scaled_color(suit, 0.68), 0.10, 0.64),
        "accent": material("Avatar_Accent", accent, 0.12, 0.46),
        "hair": material("Avatar_Hair", hair, 0.05, 0.52),
        "hair_light": material("Avatar_HairHighlights", scaled_color(hair, 1.25), 0.04, 0.50),
        "eye": material("Avatar_Iris", eye, 0.0, 0.35),
        "white": material("Avatar_EyeWhite", rgb("ffffff"), 0.0, 0.40),
        "ink": material("Avatar_Ink", rgb("27233a"), 0.0, 0.72),
        "mouth": material("Avatar_Mouth", rgb("a85f6d"), 0.0, 0.65),
        "glove": material("Avatar_Gloves", scaled_color(suit, 0.55), 0.05, 0.70),
        "shoe": material("Avatar_Shoes", rgb("20242c"), 0.10, 0.60),
        "metal": material("Avatar_Buckles", rgb("d9e1e8"), 0.75, 0.25),
    }


def add_limb(parts, name, start, end, radius_start, radius_end, mat, root, joint_mat=None, joints=True):
    parts.append(cylinder_between(name, start, end, radius_start, mat, root, radius_end=radius_end, vertices=24))
    if joints:
        joint_mat = joint_mat or mat
        parts.append(sphere(name + "Start", start, (radius_start * 0.90,) * 3, joint_mat, root, segments=24, rings=12))
        parts.append(sphere(name + "End", end, (radius_end * 0.90,) * 3, joint_mat, root, segments=24, rings=12))


def build_avatar(female):
    reset_scene()
    mat = avatar_materials(female)
    label = "Female" if female else "Male"
    root = empty("Driver" + label)
    root["avatar_type"] = label.lower()
    root["adult_age"] = 21
    root["forward_axis"] = "-Z after glTF export"
    root["outfit"] = "fitted high-neck non-explicit racing suit"
    parts = []

    # Seated legs and shoes, mostly enclosed by the cockpit in game.
    for side in (-1.0, 1.0):
        hip = (side * 0.090, 0.0, -0.090)
        knee = (side * 0.110, 0.280, -0.040)
        ankle = (side * 0.110, 0.340, -0.340)
        add_limb(parts, "Thigh_" + str(side), hip, knee, 0.075, 0.062, mat["suit"], root, joints=False)
        add_limb(parts, "Shin_" + str(side), knee, ankle, 0.060, 0.043, mat["suit_dark"], root, joints=False)
        parts.append(sphere("Knee_" + str(side), knee, (0.061, 0.061, 0.061), mat["suit"], root, segments=24, rings=12))
        parts.append(sphere("Shoe_" + str(side), (side * 0.110, 0.400, -0.370), (0.065, 0.120, 0.055), mat["shoe"], root))
        parts.append(cube("ShoeSole_" + str(side), (0.130, 0.230, 0.025), (side * 0.110, 0.400, -0.415), mat["accent"], root, 0.010))

    parts.append(sphere("Pelvis", (0.0, 0.0, -0.090), (0.170, 0.120, 0.120), mat["suit_dark"], root))
    parts.append(loft_z("TailoredTorso", [
        (-0.120, 0.150, 0.100, 0.000),
        (-0.060, 0.170, 0.120, 0.000),
        (0.060, 0.145, 0.105, 0.005),
        (0.200, 0.170, 0.120, 0.000),
        (0.320, 0.215, 0.120, -0.005),
        (0.380, 0.150, 0.095, -0.005),
    ], mat["suit"], root))
    parts.append(torus("UtilityBelt", (0.0, 0.0, -0.020), 0.145, 0.015, mat["suit_dark"], root, scale=(1.0, 0.78, 1.0)))
    parts.append(cube("BeltBuckle", (0.060, 0.025, 0.045), (0.0, 0.118, -0.020), mat["metal"], root, 0.008))
    parts.append(tube("SuitZipper", [(0.0, 0.112, -0.010), (0.0, 0.122, 0.180), (0.0, 0.105, 0.360)], 0.007, mat["accent"], root))
    parts.append(torus("HighCollar", (0.0, -0.005, 0.385), 0.076, 0.010, mat["accent"], root, scale=(1.0, 0.85, 1.0)))
    for side in (-1.0, 1.0):
        parts.append(tube("ChestStripe_" + str(side), [
            (side * 0.130, 0.075, 0.340),
            (side * 0.110, 0.115, 0.220),
            (side * 0.075, 0.110, 0.040),
        ], 0.008, mat["accent"], root))
    badge = text_object("ChestNumber", "07", (-0.085, 0.126, 0.230), 0.060, mat["accent"], root, front_text_rotation())
    parts.append(badge)
    parts.append(cylinder_between("Neck", (0.0, 0.0, 0.350), (0.0, 0.0, 0.460), 0.062, mat["skin"], root, vertices=32))

    # A tapered jaw and cheek mesh gives a cleaner anime silhouette than a box.
    parts.append(loft_z("AnimeHead", [
        (0.430, 0.045, 0.055, 0.012),
        (0.460, 0.090, 0.085, 0.008),
        (0.520, 0.135, 0.115, 0.000),
        (0.600, 0.152, 0.128, -0.005),
        (0.680, 0.148, 0.125, -0.012),
        (0.740, 0.115, 0.100, -0.018),
        (0.780, 0.035, 0.040, -0.020),
    ], mat["skin"], root, sides=40, subdivision=2))
    for side in (-1.0, 1.0):
        parts.append(sphere("Ear_" + str(side), (side * 0.145, -0.005, 0.575), (0.032, 0.025, 0.052), mat["skin"], root, segments=24, rings=12))
        parts.append(sphere("InnerEar_" + str(side), (side * 0.163, 0.008, 0.575), (0.012, 0.012, 0.028), mat["skin_shadow"], root, segments=20, rings=10))

        x = side * 0.062
        parts.append(sphere("EyeWhite_" + str(side), (x, 0.116, 0.595), (0.040, 0.012, 0.050), mat["white"], root))
        parts.append(sphere("Iris_" + str(side), (x, 0.129, 0.593), (0.022, 0.008, 0.032), mat["eye"], root, segments=24, rings=12))
        parts.append(sphere("Pupil_" + str(side), (x, 0.136, 0.592), (0.010, 0.005, 0.020), mat["ink"], root, segments=20, rings=10))
        parts.append(sphere("EyeGlint_" + str(side), (x - 0.006, 0.141, 0.608), (0.006, 0.003, 0.008), mat["white"], root, segments=16, rings=8))
        parts.append(sphere("EyeGlintSmall_" + str(side), (x + 0.007, 0.140, 0.582), (0.003, 0.002, 0.004), mat["white"], root, segments=16, rings=8))
        parts.append(tube("UpperLash_" + str(side), [
            (x - 0.038, 0.126, 0.625),
            (x, 0.137, 0.642),
            (x + 0.038, 0.126, 0.630 + side * 0.004),
        ], 0.0038, mat["ink"], root))
        parts.append(tube("Eyebrow_" + str(side), [
            (x - 0.035, 0.116, 0.665),
            (x, 0.127, 0.674),
            (x + 0.035, 0.116, 0.668),
        ], 0.0045, mat["hair"], root))
        parts.append(sphere("Blush_" + str(side), (side * 0.105, 0.103, 0.525), (0.024, 0.005, 0.012), mat["blush"], root, segments=20, rings=10))

    parts.append(sphere("Nose", (0.0, 0.133, 0.535), (0.018, 0.022, 0.025), mat["skin"], root, segments=24, rings=12))
    parts.append(tube("Smile", [(-0.032, 0.116, 0.488), (0.0, 0.130, 0.478), (0.032, 0.116, 0.488)], 0.0035, mat["mouth"], root))

    # Hair caps sit behind the face; separate locks create the anime fringe.
    parts.append(sphere("HairBack", (0.0, -0.045, 0.655), (0.165, 0.125, 0.165), mat["hair"], root, segments=40, rings=20))
    parts.append(sphere("HairCap", (0.0, -0.012, 0.715), (0.168, 0.145, 0.105), mat["hair"], root, segments=40, rings=20))
    if female:
        parts.append(loft_z("LongHair", [
            (0.180, 0.100, 0.055, -0.100),
            (0.300, 0.160, 0.085, -0.080),
            (0.480, 0.180, 0.110, -0.055),
            (0.660, 0.170, 0.130, -0.035),
            (0.750, 0.120, 0.100, -0.020),
            (0.790, 0.030, 0.030, -0.020),
        ], mat["hair"], root, sides=40, subdivision=2))
        for side in (-1.0, 1.0):
            add_limb(parts, "FaceFramingLock_" + str(side), (side * 0.130, 0.035, 0.700), (side * 0.160, 0.075, 0.480), 0.035, 0.025, mat["hair"], root, joints=False)
            add_limb(parts, "LongSideLock_" + str(side), (side * 0.160, 0.075, 0.480), (side * 0.130, 0.090, 0.300), 0.025, 0.003, mat["hair"], root, joints=False)
        add_limb(parts, "PonytailUpper", (0.0, -0.140, 0.700), (0.0, -0.250, 0.620), 0.070, 0.055, mat["hair"], root)
        add_limb(parts, "PonytailMiddle", (0.0, -0.250, 0.620), (0.0, -0.280, 0.420), 0.055, 0.035, mat["hair"], root)
        add_limb(parts, "PonytailTip", (0.0, -0.280, 0.420), (0.0, -0.220, 0.220), 0.035, 0.003, mat["hair"], root)
        parts.append(torus("HairTie", (0.0, -0.155, 0.685), 0.065, 0.012, mat["accent"], root, axis=(0.0, 1.0, 0.0)))
        fringe = [(-0.120, 0.640), (-0.060, 0.665), (0.000, 0.650), (0.060, 0.670), (0.120, 0.630)]
    else:
        fringe = [(-0.120, 0.650), (-0.060, 0.625), (0.000, 0.660), (0.060, 0.630), (0.120, 0.655)]
        for index, x in enumerate((-0.110, -0.055, 0.000, 0.055, 0.110)):
            parts.append(cylinder_between(
                "CrownSpike_%d" % index,
                (x * 0.70, -0.020, 0.770),
                (x * 1.20, -0.015, 0.845 + 0.015 * (index % 2)),
                0.035,
                mat["hair"],
                root,
                radius_end=0.002,
                vertices=16,
            ))
    for index, (x, end_z) in enumerate(fringe):
        parts.append(cylinder_between(
            "Fringe_%d" % index,
            (x * 0.750, 0.075, 0.745),
            (x, 0.135, end_z),
            0.034 if female else 0.038,
            mat["hair"],
            root,
            radius_end=0.003,
            vertices=16,
        ))
    for side in (-1.0, 1.0):
        parts.append(tube("HairHighlight_" + str(side), [
            (side * 0.040, 0.070, 0.790),
            (side * 0.090, 0.090, 0.740),
            (side * 0.120, 0.090, 0.690),
        ], 0.004, mat["hair_light"], root))

    # Seated arms with the hands wrapped around the car's steering wheel.
    for side in (-1.0, 1.0):
        shoulder = (side * 0.185, 0.000, 0.305)
        elbow = (side * 0.245, 0.140, 0.130)
        wrist = (side * 0.115, 0.340, 0.230)
        parts.append(sphere("SleeveCap_" + str(side), shoulder, (0.065, 0.075, 0.070), mat["suit"], root, segments=24, rings=12))
        add_limb(
            parts,
            "UpperArm_" + str(side),
            shoulder,
            elbow,
            0.052 if not female else 0.045,
            0.040,
            mat["suit"] if not female else mat["skin"],
            root,
            joints=False,
        )
        parts.append(sphere("Elbow_" + str(side), elbow, (0.042, 0.042, 0.042), mat["skin"], root, segments=24, rings=12))
        add_limb(parts, "Forearm_" + str(side), elbow, wrist, 0.042, 0.030, mat["skin"], root, joints=False)
        parts.append(sphere("GlovePalm_" + str(side), (side * 0.110, 0.370, 0.230), (0.045, 0.065, 0.035), mat["glove"], root, segments=24, rings=12))
        for finger in range(4):
            x = side * 0.110 + (finger - 1.5) * 0.018
            parts.append(cylinder_between(
                "GloveFinger_%s_%s" % (side, finger),
                (x, 0.390, 0.235),
                (x, 0.425, 0.215),
                0.008,
                mat["glove"],
                root,
                radius_end=0.006,
                vertices=12,
            ))
        parts.append(cylinder_between(
            "GloveThumb_" + str(side),
            (side * 0.085, 0.365, 0.225),
            (side * 0.070, 0.400, 0.245),
            0.010,
            mat["glove"],
            root,
            radius_end=0.007,
            vertices=12,
        ))

    join_objects(parts, "Driver" + label + "Mesh", root)
    return root


def model_stats(root):
    meshes = [obj for obj in root.children_recursive if obj.type == "MESH"]
    vertices = sum(len(obj.data.vertices) for obj in meshes)
    triangles = sum(sum(len(poly.vertices) - 2 for poly in obj.data.polygons) for obj in meshes)
    return len(meshes), vertices, triangles


def export_model(root, filename):
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    root.select_set(True)
    for child in root.children_recursive:
        child.select_set(True)
    bpy.context.view_layer.objects.active = root
    path = os.path.join(DEFAULT_OUTPUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_extras=True,
        export_yup=True,
        export_animations=False,
        export_cameras=False,
        export_lights=False,
    )
    meshes, vertices, triangles = model_stats(root)
    print("MODEL_EXPORTED %s meshes=%d vertices=%d triangles=%d bytes=%d" % (
        filename, meshes, vertices, triangles, os.path.getsize(path)
    ))


def point_at(obj, target):
    direction = Vector(target) - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def setup_preview(kind):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 6
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 4
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = False
    scene.render.resolution_x = 960 if kind == "car" else 720
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = -0.7
    scene.view_settings.gamma = 1.0

    world = bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.30, 0.38, 0.48, 1.0)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.45
    scene.world = world

    ground_mat = material("PreviewGround", rgb("c9d8e2"), 0.0, 0.82)
    ground_z = -0.020 if kind == "car" else -0.440
    cube("PreviewGround", (200.0, 200.0, 0.020), (0.0, 0.0, ground_z), ground_mat, bevel=0.0)

    for name, location, energy, size in (
        ("Key", (2.5, 3.5, 5.0), 550.0 if kind == "car" else 180.0, 4.0),
        ("Fill", (-3.0, 1.0, 2.8), 350.0 if kind == "car" else 120.0, 3.0),
        ("Rim", (0.0, -3.0, 4.0), 500.0 if kind == "car" else 160.0, 3.0),
    ):
        data = bpy.data.lights.new(name, "AREA")
        data.energy = energy
        data.shape = "DISK"
        data.size = size
        obj = bpy.data.objects.new(name, data)
        scene.collection.objects.link(obj)
        obj.location = location
        point_at(obj, (0.0, 0.0, 0.4))

    camera_data = bpy.data.cameras.new("PreviewCamera")
    camera = bpy.data.objects.new("PreviewCamera", camera_data)
    scene.collection.objects.link(camera)
    camera_data.type = "ORTHO"
    scene.camera = camera
    return camera


def render_preview(root, kind, preview_dir):
    os.makedirs(preview_dir, exist_ok=True)
    camera = setup_preview(kind)
    scene = bpy.context.scene
    if kind == "car":
        views = (
            ("race_car_preview.png", (4.2, 5.0, 3.0), (0.0, 0.0, 0.650), 5.60),
            ("race_car_rear_preview.png", (4.0, -5.0, 2.8), (0.0, -0.250, 0.700), 5.50),
        )
    else:
        label = "female" if root.name == "DriverFemale" else "male"
        views = (
            (label + "_avatar_preview.png", (1.8, 3.0, 1.350), (0.0, 0.0, 0.200), 1.450),
        )
    for filename, position, target, scale in views:
        camera.location = position
        camera.data.ortho_scale = scale
        point_at(camera, target)
        scene.render.filepath = os.path.join(preview_dir, filename)
        bpy.ops.render.render(write_still=True)
        print("PREVIEW_RENDERED " + scene.render.filepath)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--preview-dir")
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    args = parser.parse_args(argv)
    os.makedirs(DEFAULT_OUTPUT_DIR, exist_ok=True)

    car = build_race_car()
    export_model(car, "race_car.glb")
    if args.preview_dir:
        render_preview(car, "car", args.preview_dir)

    for female, filename in ((False, "driver_male.glb"), (True, "driver_female.glb")):
        avatar = build_avatar(female)
        export_model(avatar, filename)
        if args.preview_dir:
            render_preview(avatar, "avatar", args.preview_dir)

    print("ALL_RACER_MODELS_CREATED")


if __name__ == "__main__":
    main()
