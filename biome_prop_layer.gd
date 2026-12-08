@tool
class_name BiomePropLayer
extends Resource

@export var layer_name: String = "Props"
@export var assets: Array[String] = []
@export var count: int = 100
@export var randomize_total: bool = false
@export var randomize_weights: bool = false

@export_group("Placement")
@export_range(0.0, 1.0) var min_normal_y: float = 0.75
@export var min_scale: float = 0.8
@export var max_scale: float = 1.3
@export var y_sink: float = 0.08
@export_range(0.0, 1.0) var slope_align: float = 0.25
@export var spacing: float = 0.0
@export var above_water_offset: float = 0.40
@export var max_elevation: float = 100.0
@export var min_river_mask: float = -1.0
@export var clear_radius: float = 0.0
@export var ignore_paths: bool = false

@export_group("Clustering")
@export var cluster_frequency: float = 0.0
@export var cluster_threshold: float = -0.10
@export var seed_offset: int = 500

@export_group("Rendering & Collision")
@export_enum("none", "tree", "rock") var collision_type: String = "none"
@export var snow_tint: bool = false
@export var cast_shadows: bool = false
@export var visibility_end: float = 80.0
