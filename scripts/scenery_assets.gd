class_name SceneryAssetLibrary
extends RefCounted

## Loads the curated CC0 GLBs and splits imported multi-material meshes into
## independent surfaces suitable for MultiMesh instancing.
const PATHS: Dictionary = {
    "mountain_with_trees": "res://assets/scenery/mountain-with-trees.glb",
    "rocky_mountain": "res://assets/scenery/rocky-mountain.glb",
    "hills_with_trees": "res://assets/scenery/hills-with-trees.glb",
    "pine": "res://assets/scenery/pine-tree.glb",
    "tall_pine": "res://assets/scenery/tall-pine-tree.glb",
    "tall_rock": "res://assets/scenery/tall-rock.glb",
    "bush": "res://assets/scenery/bush.glb",
    "wildflowers": "res://assets/scenery/wildflowers.glb",
    "mountain": "res://assets/scenery/mountain.glb",
    "short_cactus": "res://assets/scenery/short-cactus.glb",
    "tall_cactus": "res://assets/scenery/tall-cactus.glb",
    "flowering_cactus": "res://assets/scenery/flowering-cactus.glb",
    "dead_tree": "res://assets/scenery/dead-tree.glb",
    "group_trees": "res://assets/scenery/group-of-trees.glb",
    "oak": "res://assets/scenery/oak-tree.glb",
    "broad_tree": "res://assets/scenery/broad-green-tree.glb",
    "fallen_log": "res://assets/scenery/fallen-log.glb",
    "stack_logs": "res://assets/scenery/stack-of-logs.glb",
    "fern": "res://assets/scenery/fern-like-plant.glb",
    "mossy_rock": "res://assets/scenery/mossy-rock.glb",
    "cloud": "res://assets/scenery/cloud.glb",
    "start_gantry": "res://assets/scenery/race-start-gantry.glb",
    "grandstand": "res://assets/scenery/covered-grandstand.glb",
    "event_tent": "res://assets/scenery/event-tent.glb",
    "green_flag": "res://assets/scenery/green-flag.glb",
    "red_flag": "res://assets/scenery/red-flag.glb",
    "signpost": "res://assets/scenery/signpost.glb",
    "traffic_cone": "res://assets/scenery/traffic-cone.glb",
    "grass_tuft": "res://assets/scenery/tuft-of-grass.glb",
}

var _templates: Dictionary = {}
var _materials: Dictionary = {}


func get_template(key: String) -> Dictionary:
    if _templates.has(key):
        return _templates[key]
    if not PATHS.has(key):
        push_error("Unknown scenery asset: " + key)
        return {}
    var packed: PackedScene = load(PATHS[key]) as PackedScene
    if packed == null:
        push_error("Could not load scenery asset: " + PATHS[key])
        return {}
    var model: Node3D = packed.instantiate() as Node3D
    if model == null:
        push_error("Scenery root is not Node3D: " + key)
        return {}
    var parts: Array[Dictionary] = []
    _collect_parts(model, Transform3D.IDENTITY, parts)
    var bounds: AABB = AABB()
    var has_bounds: bool = false
    var radius: float = 0.0
    for part in parts:
        var mesh: Mesh = part["mesh"] as Mesh
        var transformed: AABB = (part["transform"] as Transform3D) * mesh.get_aabb()
        if not has_bounds:
            bounds = transformed
            has_bounds = true
        else:
            bounds = bounds.merge(transformed)
    if has_bounds:
        radius = Vector2(bounds.size.x, bounds.size.z).length() * 0.5
    var result: Dictionary = {
        "parts": parts,
        "bounds": bounds,
        "radius": radius,
    }
    model.free()
    _templates[key] = result
    return result


func _collect_parts(node: Node3D, parent_transform: Transform3D, parts: Array[Dictionary]) -> void:
    var current: Transform3D = parent_transform * node.transform
    if node is MeshInstance3D:
        var instance: MeshInstance3D = node as MeshInstance3D
        if instance.mesh != null and instance.is_visible():
            for surface_index in range(instance.mesh.get_surface_count()):
                var arrays: Array = instance.mesh.surface_get_arrays(surface_index)
                if arrays[Mesh.ARRAY_VERTEX] == null:
                    continue
                var surface_mesh: ArrayMesh = ArrayMesh.new()
                surface_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
                var material: Material = instance.get_active_material(surface_index)
                if material == null:
                    material = instance.mesh.surface_get_material(surface_index)
                parts.append({
                    "mesh": surface_mesh,
                    "material": _comic_material(material),
                    "transform": current,
                })
    for child in node.get_children():
        if child is Node3D:
            _collect_parts(child as Node3D, current, parts)


func _comic_material(source: Material) -> Material:
    if source == null:
        var fallback: StandardMaterial3D = StandardMaterial3D.new()
        fallback.albedo_color = Color("b7c4b0")
        fallback.roughness = 0.9
        return fallback
    var key: int = source.get_instance_id()
    if _materials.has(key):
        return _materials[key] as Material
    var standard: StandardMaterial3D = source as StandardMaterial3D
    if standard == null:
        return source
    var material: StandardMaterial3D = standard.duplicate() as StandardMaterial3D
    material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
    material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
    material.roughness = maxf(material.roughness, 0.65)
    _materials[key] = material
    return material
