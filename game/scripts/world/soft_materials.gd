class_name SoftMaterials
extends RefCounted

const LAND_TILES: CompressedTexture2DArray = preload("res://assets/textures/land_tiles.png")

const AM_ROCKFACE: Texture2D = preload("res://assets/textures/am/am_rockface.png")
const AM_LEAVES: Texture2D = preload("res://assets/textures/am/am_leaves.png")

const WC_MEADOW: Texture2D = preload("res://assets/textures/watercolor/wc_meadow.png")
const WC_FOLIAGE: Texture2D = preload("res://assets/textures/watercolor/wc_foliage.png")
const WC_BARK: Texture2D = preload("res://assets/textures/watercolor/wc_bark.png")
const WC_SANDSTONE: Texture2D = preload("res://assets/textures/watercolor/wc_sandstone.png")
const WC_COBBLE: Texture2D = preload("res://assets/textures/watercolor/wc_cobble.png")
const WC_WOOD: Texture2D = preload("res://assets/textures/watercolor/wc_wood.png")
const WC_THATCH: Texture2D = preload("res://assets/textures/watercolor/wc_thatch.png")
const WC_WATER: Texture2D = preload("res://assets/textures/watercolor/wc_water.png")
const WC_PAPER: Texture2D = preload("res://assets/textures/watercolor/wc_paper.png")

var surface := ShaderMaterial.new()
var surface_ink := ShaderMaterial.new()
var morph := ShaderMaterial.new()
var foliage := ShaderMaterial.new()
var glow := ShaderMaterial.new()
var dark := ShaderMaterial.new()
var rock := ShaderMaterial.new()
var rock_cool := ShaderMaterial.new()
var rock_home := ShaderMaterial.new()
var water := ShaderMaterial.new()
var fall := ShaderMaterial.new()
var cloud := ShaderMaterial.new()
var craft := ShaderMaterial.new()
var plant := ShaderMaterial.new()
var herb := ShaderMaterial.new()


static func bind_land(material: ShaderMaterial) -> void:
	material.set_shader_parameter("wc_meadow", WC_MEADOW)
	material.set_shader_parameter("wc_sandstone", WC_SANDSTONE)


static func _static_init() -> void:
	var bed := preload("res://shaders/pool_bed.gdshader")
	bed.set_default_texture_parameter("wc_meadow", WC_MEADOW)
	bed.set_default_texture_parameter("wc_water", WC_WATER)
	preload("res://shaders/pool_water.gdshader").set_default_texture_parameter("wc_water", WC_WATER)


func _init(show_ink: bool = true, glow_strength: float = 1.2) -> void:
	surface.shader = preload("res://shaders/soft_surface.gdshader")
	surface_ink.shader = surface.shader
	morph.shader = preload("res://shaders/soft_morph.gdshader")
	foliage.shader = preload("res://shaders/soft_foliage.gdshader")
	glow.shader = preload("res://shaders/flat_color.gdshader")
	glow.set_shader_parameter("strength", glow_strength)
	dark.shader = glow.shader
	rock.shader = preload("res://shaders/soft_rock.gdshader")
	rock_cool.shader = rock.shader
	rock_home.shader = preload("res://shaders/home_rock.gdshader")
	water.shader = preload("res://shaders/soft_water.gdshader")
	fall.shader = water.shader
	cloud.shader = preload("res://shaders/soft_cloud.gdshader")
	_paint_tiles()
	for material: ShaderMaterial in [surface, surface_ink, rock, rock_cool, rock_home]:
		bind_land(material)
	for material: ShaderMaterial in [rock, rock_cool, rock_home]:
		material.set_shader_parameter("am_rockface", AM_ROCKFACE)
	for material: ShaderMaterial in [surface, surface_ink, rock, rock_cool, craft]:
		material.set_shader_parameter("wc_cobble", WC_COBBLE)
	for material: ShaderMaterial in [plant, foliage, herb, morph]:
		material.set_shader_parameter("wc_foliage", WC_FOLIAGE)
	for material: ShaderMaterial in [plant, morph, foliage]:
		material.set_shader_parameter("am_leaves", AM_LEAVES)
	for material: ShaderMaterial in [plant, morph]:
		material.set_shader_parameter("wc_bark", WC_BARK)
	craft.set_shader_parameter("wc_wood", WC_WOOD)
	craft.set_shader_parameter("wc_thatch", WC_THATCH)
	cloud.set_shader_parameter("wc_paper", WC_PAPER)
	for material: ShaderMaterial in [water, fall]:
		material.set_shader_parameter("wc_water", WC_WATER)
	for live: ShaderMaterial in [craft, plant, herb, water, fall, cloud, foliage, surface, surface_ink, rock, rock_cool, rock_home, morph]:
		ShaderFeed.watch(live)
	var grain: Texture2D = preload("res://assets/textures/soft_grain.png")
	var wash: Texture2D = preload("res://assets/textures/paint_wash.png")
	var meadow: Texture2D = preload("res://assets/textures/meadow_wash.png")
	for material: ShaderMaterial in [plant, craft]:
		material.set_shader_parameter("wash_map", wash)
	for material: ShaderMaterial in [surface, surface_ink, rock, rock_cool, rock_home]:
		material.set_shader_parameter("meadow_paper", meadow)
	for material: ShaderMaterial in [surface, surface_ink, morph, foliage]:
		material.set_shader_parameter("wash_map", wash)
		material.set_shader_parameter("meadow_map", meadow)
	for material: ShaderMaterial in [surface, surface_ink, rock, rock_cool, rock_home, water, fall]:
		material.set_shader_parameter("land_tiles", LAND_TILES)
	for material: ShaderMaterial in [rock, rock_cool, rock_home, water, fall]:
		material.set_shader_parameter("grain", grain)
	rock_cool.set_shader_parameter("rock_mid", Color("a49c96"))
	rock_cool.set_shader_parameter("rock_light", Color("beb6ad"))
	rock_cool.set_shader_parameter("rock_dark", Color("857d79"))
	water.set_shader_parameter("foam", Color("efe8de"))
	fall.set_shader_parameter("foam", Color("efe8de"))
	fall.set_shader_parameter("falling", 1.0)
	if show_ink:
		var ink := ShaderMaterial.new()
		ink.shader = preload("res://shaders/ink_line.gdshader")
		surface_ink.next_pass = ink
		ShaderFeed.watch(ink)
		var morph_ink := ShaderMaterial.new()
		morph_ink.shader = ink.shader
		morph_ink.set_shader_parameter("morph", 1.0)
		morph_ink.set_shader_parameter("fade_near", 28.0)
		morph_ink.set_shader_parameter("fade_far", 45.0)
		morph.next_pass = morph_ink
		ShaderFeed.watch(morph_ink)


var _tufts: Dictionary[String, ShaderMaterial] = {}

const LEAF_NEAR: String = """
	float leaf_gap = length(VERTEX);
	if (leaf_gap < 2.4 && !IN_SHADOW_PASS && COLOR.g > max(COLOR.r, COLOR.b) * 1.04 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > smoothstep(0.9, 2.4, leaf_gap)) {
		discard;
	}
"""


func leaf_paint() -> ShaderMaterial:
	var both := Shader.new()
	both.code = surface.shader.code.replace("render_mode specular_disabled;", "render_mode specular_disabled, cull_disabled;").replace("void fragment() {", "void fragment() {\n\tNORMAL = FRONT_FACING ? NORMAL : -NORMAL;" + LEAF_NEAR)
	var leaf: ShaderMaterial = surface.duplicate()
	leaf.shader = both
	ShaderFeed.watch(leaf)
	return leaf


func tuft_paint(kind: String) -> ShaderMaterial:
	if _tufts.has(kind):
		return _tufts[kind]
	var base: ShaderMaterial = pick(kind, false)
	var near := Shader.new()
	near.code = base.shader.code.replace("void fragment() {", "void fragment() {" + LEAF_NEAR)
	var tuft: ShaderMaterial = base.duplicate()
	tuft.shader = near
	ShaderFeed.watch(tuft)
	_tufts[kind] = tuft
	return tuft


func stream_paint() -> ShaderMaterial:
	var stream: ShaderMaterial = water.duplicate()
	stream.shader = preload("res://shaders/home_stream.gdshader")
	ShaderFeed.watch(stream)
	return stream


func pond_paint() -> ShaderMaterial:
	var pond := ShaderMaterial.new()
	pond.shader = preload("res://shaders/home_pond.gdshader")
	pond.set_shader_parameter("grain", water.get_shader_parameter("grain"))
	pond.set_shader_parameter("land_tiles", LAND_TILES)
	pond.set_shader_parameter("wc_water", WC_WATER)
	pond.set_shader_parameter("foam", Color("efe8de"))
	ShaderFeed.watch(pond)
	return pond


func ground() -> SoftMaterials:
	for material: ShaderMaterial in [surface, surface_ink]:
		material.set_shader_parameter("land", true)
	return self


func set_unify(plants: Vector2, rocks: Vector2) -> void:
	for material: ShaderMaterial in [morph, morph.next_pass]:
		_set_range(material, plants)
	_set_range(rock_home, rocks)


func _set_range(material: ShaderMaterial, span: Vector2) -> void:
	if material:
		material.set_shader_parameter("unify_near", span.x)
		material.set_shader_parameter("unify_far", span.y)


func pick(kind: String, inked: bool) -> ShaderMaterial:
	match kind:
		"zone_glow":
			return glow
		"zone_dark":
			return dark
		"zone_plain":
			return surface
		"zone_rock":
			return rock
		"zone_rock_cool":
			return rock_cool
		"zone_rock_home":
			return rock_home
		"zone_water":
			return water
		"zone_fall":
			return fall
		"zone_cloud":
			return cloud
		"zone_morph":
			return morph
		"zone_craft":
			return craft
		"zone_plant":
			return plant
		"zone_herb":
			return herb
		"zone_foliage":
			return foliage
	return surface_ink if inked else surface


func _paint_tiles() -> void:
	craft.shader = preload("res://shaders/paint_craft.gdshader")
	plant.shader = preload("res://shaders/paint_plant.gdshader")
	herb.shader = preload("res://shaders/paint_herb.gdshader")
	var tiles: CompressedTexture2DArray = preload("res://assets/textures/paint_tiles.png")
	craft.set_shader_parameter("paint_tiles", tiles)
	plant.set_shader_parameter("paint_tiles", tiles)
	var line := ShaderMaterial.new()
	line.shader = preload("res://shaders/paint_ink.gdshader")
	craft.next_pass = line
	ShaderFeed.watch(line)


func load_meshes(path: String, inked: bool) -> Array[ArrayMesh]:
	var meshes: Array[ArrayMesh] = []
	if not ResourceLoader.exists(path):
		return meshes
	var root := (load(path) as PackedScene).instantiate()
	for found: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: ArrayMesh = found.mesh.duplicate()
		for i in mesh.get_surface_count():
			var source := mesh.surface_get_material(i)
			mesh.surface_set_material(i, pick(source.resource_name if source else "", inked))
		meshes.append(mesh)
	root.free()
	return meshes


static func sync_weather(tint: Vector3, ambient: Vector3, haze: Color, sky: Vector3, darkening: float, rain: float) -> void:
	var tracked := ShaderFeed._tracked()
	for id: int in tracked.keys():
		var material := (tracked[id] as WeakRef).get_ref() as ShaderMaterial
		if material == null:
			tracked.erase(id)
			continue
		var shader := material.shader
		if shader == preload("res://shaders/ink_line.gdshader"):
			material.set_shader_parameter("ink_mix", 0.82 + darkening * 0.055)
			continue
		if shader == preload("res://shaders/paint_ink.gdshader"):
			material.set_shader_parameter("ink_mix", 0.88 + darkening * 0.035)
			continue
		if shader in [preload("res://shaders/soft_water.gdshader"), preload("res://shaders/home_pond.gdshader"), preload("res://shaders/lake_creek.gdshader"), preload("res://shaders/home_stream.gdshader")]:
			material.set_shader_parameter("day_tint", tint * Vector3(1.09, 0.96, 0.93))
			material.set_shader_parameter("reflected_sky", sky.lerp(Vector3(0.72, 0.78, 0.80), 0.18 * (1.0 - darkening)))
			continue
		if shader == preload("res://shaders/dig_water.gdshader") or shader == preload("res://shaders/pool_water.gdshader"):
			material.set_shader_parameter("reflected_sky", sky)
		if shader == preload("res://shaders/flora_ripple.gdshader"):
			material.set_shader_parameter("rain_mix", rain)
		if shader == preload("res://shaders/fishing_fish.gdshader"):
			material.set_shader_parameter("fish_night", darkening)
		material.set_shader_parameter("ambient_linear", ambient)
		material.set_shader_parameter("haze_color", haze)
		material.set_shader_parameter("day_tint", tint)


static func crowd(mesh: Mesh, count: int = 0) -> MultiMesh:
	var made := MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_colors = true
	made.use_custom_data = true
	made.mesh = mesh
	made.instance_count = count
	return made


static func crowd_view(crowded: MultiMesh) -> MultiMeshInstance3D:
	var view := MultiMeshInstance3D.new()
	view.multimesh = crowded
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return view


static func triangles(mesh: ArrayMesh) -> int:
	var total := 0
	for i in mesh.get_surface_count():
		total += mesh.surface_get_array_index_len(i) / 3
	return total
