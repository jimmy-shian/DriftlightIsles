class_name ShaderFeed
extends RefCounted

const TRACKED: StringName = &"_driftlight_shader_materials"


static func _tracked() -> Dictionary:
	var loop: MainLoop = Engine.get_main_loop()
	if not loop.has_meta(TRACKED):
		loop.set_meta(TRACKED, {})
	return loop.get_meta(TRACKED)


static func watch(material: ShaderMaterial) -> void:
	_tracked()[material.get_instance_id()] = weakref(material)


static func send(parameter: String, value: Variant) -> void:
	var materials: Dictionary = _tracked()
	for id: int in materials.keys():
		var material := (materials[id] as WeakRef).get_ref() as ShaderMaterial
		if material == null:
			materials.erase(id)
		else:
			material.set_shader_parameter(parameter, value)
