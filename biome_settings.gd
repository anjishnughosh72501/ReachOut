@tool
class_name BiomeSettings
extends Resource

@export var biome_name: String = "Biome"

@export_group("Sky & Clouds")
@export var sky_panorama: Texture2D
@export var sky_top_color: Color = Color(0.28, 0.50, 0.76)
@export var sky_horizon_color: Color = Color(0.68, 0.79, 0.76)
@export var sky_ground_color: Color = Color(0.18, 0.24, 0.16)
@export var cloud_color: Color = Color(0.96, 0.98, 1.0)
@export_range(0.0, 1.0) var cloud_density: float = 0.45

@export_group("Fog")
@export var fog_color: Color = Color(0.66, 0.76, 0.70)
@export_range(0.0, 0.02, 0.0002) var fog_density: float = 0.0025

@export_group("Lighting")
@export var sun_color: Color = Color(1.0, 0.96, 0.88)
@export_range(0.0, 3.0) var sun_energy: float = 1.25
@export var ambient_color: Color = Color(0.55, 0.65, 0.58)
@export_range(0.0, 2.0) var ambient_energy: float = 0.45

@export_group("Weather Particles")
@export_range(0.0, 1.0) var snow_intensity: float = 0.0
@export_range(0.0, 1.0) var sand_intensity: float = 0.0

@export_group("Vegetation & Props")
@export var terrain_roughness: float = 0.94
@export var seed_offset: int = 1000
@export var prop_layers: Array[BiomePropLayer] = []
