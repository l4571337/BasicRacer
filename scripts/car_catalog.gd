class_name CarCatalog
extends RefCounted

## Selectable Kayque cars. RacerCar.CarStyle reserves 0/1 for its legacy models,
## so the selectable Kayque styles start at 2 and follow this array's order.
const FIRST_KAYQUE_STYLE: int = 2
const COUNT: int = 4
const DEFAULT_STYLE: int = FIRST_KAYQUE_STYLE + 2

const PITANGA_SCENE: PackedScene = preload("res://assets/models/cars/car_pitanga.glb")
const FACHO_SCENE: PackedScene = preload("res://assets/models/cars/car_facho.glb")
const SERRANO_SCENE: PackedScene = preload("res://assets/models/cars/car_serrano.glb")
const BAIXIO_SCENE: PackedScene = preload("res://assets/models/cars/car_baixio.glb")

const DEFINITIONS: Array[Dictionary] = [
    {
        "id": "pitanga",
        "name": "Pitanga",
        "drive": "FWD",
        "behavior": "Stable | easy grip",
        "description": "1972 compact hatchback. Forgiving front-wheel-drive balance, predictable grip, and calm steering.",
        "scene": PITANGA_SCENE,
        "wheel_radius": 0.29,
        "driver_position": Vector3(-0.28, 0.72, 0.28),
        "driver_scale": 0.75,
        "collision_radius": 0.80,
        "collision_height": 4.0,
        "strut_radius": 0.020,
        "handling": {
            "max_speed": 44.0,
            "max_reverse_speed": 8.0,
            "offroad_max_speed": 9.0,
            "acceleration": 12.0,
            "reverse_acceleration": 9.0,
            "braking": 24.0,
            "friction": 0.9,
            "offroad_drag": 11.0,
            "handbrake_drag": 2.8,
            "rolling_resistance": 0.9,
            "aerodynamic_drag": 0.0022,
            "mass": 930.0,
            "wheelbase": 2.28,
            "axle_track_width": 1.38,
            "cg_height": 0.42,
            "front_static_load": 0.60,
            "max_steer_angle": 0.52,
            "front_cornering_stiffness": 34.0,
            "rear_cornering_stiffness": 40.0,
            "suspension_stiffness": 82.0,
            "suspension_damping": 13.0,
            "max_suspension_compression": 0.20,
            "max_suspension_extension": 0.15,
            "road_surface_mu": 1.20,
            "loose_surface_mu": 0.90,
            "offroad_surface_mu": 0.46,
        },
    },
    {
        "id": "facho",
        "name": "Facho",
        "drive": "RWD",
        "behavior": "Agile | controlled slide",
        "description": "1974 rear-wheel-drive coupe. Sharper steering, strong acceleration, and a responsive but stability-assisted slide.",
        "scene": FACHO_SCENE,
        "wheel_radius": 0.30,
        "driver_position": Vector3(-0.30, 0.66, 0.22),
        "driver_scale": 0.68,
        "collision_radius": 0.82,
        "collision_height": 4.5,
        "strut_radius": 0.020,
        "handling": {
            "max_speed": 48.0,
            "max_reverse_speed": 8.0,
            "offroad_max_speed": 8.0,
            "acceleration": 14.0,
            "reverse_acceleration": 9.0,
            "braking": 23.0,
            "friction": 0.8,
            "offroad_drag": 12.0,
            "handbrake_drag": 2.2,
            "rolling_resistance": 0.8,
            "aerodynamic_drag": 0.0022,
            "mass": 1020.0,
            "wheelbase": 2.42,
            "axle_track_width": 1.42,
            "cg_height": 0.39,
            "front_static_load": 0.47,
            "max_steer_angle": 0.56,
            "front_cornering_stiffness": 34.0,
            "rear_cornering_stiffness": 30.0,
            "suspension_stiffness": 88.0,
            "suspension_damping": 14.0,
            "max_suspension_compression": 0.20,
            "max_suspension_extension": 0.16,
            "road_surface_mu": 1.17,
            "loose_surface_mu": 0.88,
            "offroad_surface_mu": 0.45,
        },
    },
    {
        "id": "serrano",
        "name": "Serrano",
        "drive": "AWD",
        "behavior": "Balanced | all-surface",
        "description": "1985 turbo all-wheel-drive sedan. Balanced speed, braking, cornering, and loose-surface traction.",
        "scene": SERRANO_SCENE,
        "wheel_radius": 0.31,
        "driver_position": Vector3(-0.32, 0.74, 0.32),
        "driver_scale": 0.74,
        "collision_radius": 0.86,
        "collision_height": 4.7,
        "strut_radius": 0.022,
        "handling": {
            "max_speed": 46.0,
            "max_reverse_speed": 8.0,
            "offroad_max_speed": 12.0,
            "acceleration": 13.0,
            "reverse_acceleration": 9.0,
            "braking": 25.0,
            "friction": 0.9,
            "offroad_drag": 8.5,
            "handbrake_drag": 2.5,
            "rolling_resistance": 0.9,
            "aerodynamic_drag": 0.0022,
            "mass": 1240.0,
            "wheelbase": 2.62,
            "axle_track_width": 1.54,
            "cg_height": 0.37,
            "front_static_load": 0.50,
            "max_steer_angle": 0.52,
            "front_cornering_stiffness": 36.0,
            "rear_cornering_stiffness": 36.0,
            "suspension_stiffness": 86.0,
            "suspension_damping": 14.0,
            "max_suspension_compression": 0.23,
            "max_suspension_extension": 0.18,
            "road_surface_mu": 1.20,
            "loose_surface_mu": 1.00,
            "offroad_surface_mu": 0.50,
        },
    },
    {
        "id": "baixio",
        "name": "Baixio 28",
        "drive": "AWD",
        "behavior": "Soft | off-road grip",
        "description": "1996 raised 4x4 hatchback. Lower tarmac speed, long-travel suspension, and strong loose/off-road grip.",
        "scene": BAIXIO_SCENE,
        "wheel_radius": 0.39,
        "driver_position": Vector3(-0.36, 0.92, 0.30),
        "driver_scale": 0.82,
        "collision_radius": 0.98,
        "collision_height": 4.7,
        "strut_radius": 0.028,
        "handling": {
            "max_speed": 42.0,
            "max_reverse_speed": 8.0,
            "offroad_max_speed": 16.0,
            "acceleration": 11.8,
            "reverse_acceleration": 9.0,
            "braking": 22.0,
            "friction": 1.0,
            "offroad_drag": 6.0,
            "handbrake_drag": 2.2,
            "rolling_resistance": 1.2,
            "aerodynamic_drag": 0.0022,
            "mass": 1680.0,
            "wheelbase": 2.54,
            "axle_track_width": 1.69,
            "cg_height": 0.61,
            "front_static_load": 0.50,
            "max_steer_angle": 0.58,
            "front_cornering_stiffness": 30.0,
            "rear_cornering_stiffness": 32.0,
            "suspension_stiffness": 68.0,
            "suspension_damping": 11.5,
            "max_suspension_compression": 0.34,
            "max_suspension_extension": 0.26,
            "road_surface_mu": 1.16,
            "loose_surface_mu": 1.08,
            "offroad_surface_mu": 0.58,
        },
    },
]


static func is_kayque_style(style: int) -> bool:
    return style >= FIRST_KAYQUE_STYLE and style < FIRST_KAYQUE_STYLE + COUNT


static func style_for_index(index: int) -> int:
    return FIRST_KAYQUE_STYLE + clampi(index, 0, COUNT - 1)


static func index_for_style(style: int) -> int:
    return clampi(style - FIRST_KAYQUE_STYLE, 0, COUNT - 1)


static func get_definition(style: int) -> Dictionary:
    if not is_kayque_style(style):
        return {}
    return DEFINITIONS[style - FIRST_KAYQUE_STYLE]


static func get_car_name(style: int) -> String:
    var definition: Dictionary = get_definition(style)
    if not definition.is_empty():
        return str(definition.name)
    return "Race car" if style == 0 else "Rally car"


static func get_drive(style: int) -> String:
    return str(get_definition(style).get("drive", ""))


static func get_behavior(style: int) -> String:
    return str(get_definition(style).get("behavior", "Legacy handling"))
