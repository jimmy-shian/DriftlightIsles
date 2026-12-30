class_name QualityProfile
extends RefCounted

const HIGH_RATE: float = 118.0
const DEFAULT_RATE: String = "60"
const MAX_SHADOW_SIZE: int = 8192
const SHADOW_SIZE: String = "rendering/lights_and_shadows/directional_shadow/size"
const SHADOW_BITS: String = "rendering/lights_and_shadows/directional_shadow/16_bits"
const SHADOW_FILTER: String = "rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"
const BASE: StringName = &"quality_base"

static var refresh_probe: Callable = Callable()


static func supports_high_rate() -> bool:
	var rate: float = float(refresh_probe.call()) if refresh_probe.is_valid() else DisplayServer.screen_get_refresh_rate()
	return rate >= HIGH_RATE


static func apply_frame_rate(choice: String) -> void:
	var allowed: bool = choice in ["30", "60"] or (choice == "120" and supports_high_rate())
	Engine.max_fps = int(choice if allowed else DEFAULT_RATE)


static func shadow_size(level: String) -> int:
	var base: int = int(ProjectSettings.get_setting_with_override(SHADOW_SIZE))
	match level:
		"low":
			return base >> 1
		"high":
			return mini(base * 2, MAX_SHADOW_SIZE)
	return base


static func shadow_filter(level: String) -> int:
	var base: int = int(ProjectSettings.get_setting_with_override(SHADOW_FILTER))
	return clampi(base + _shift(level), RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)


static func apply(level: String, viewport: Viewport, sun: DirectionalLight3D, _environment: Environment) -> void:
	if viewport != null:
		if not viewport.has_meta(BASE):
			viewport.set_meta(BASE, [viewport.scaling_3d_scale, viewport.msaa_3d])
		var base: Array = viewport.get_meta(BASE)
		viewport.scaling_3d_scale = float(base[0]) * (0.75 if level == "low" else 1.0)
		viewport.msaa_3d = clampi(int(base[1]) + _shift(level), Viewport.MSAA_DISABLED, Viewport.MSAA_8X) as Viewport.MSAA
	if sun != null:
		if not sun.has_meta(BASE):
			sun.set_meta(BASE, sun.directional_shadow_max_distance)
		var reach: float = {"low": 0.7, "high": 1.25}.get(level, 1.0)
		sun.directional_shadow_max_distance = float(sun.get_meta(BASE)) * reach
	RenderingServer.directional_shadow_atlas_set_size(shadow_size(level), bool(ProjectSettings.get_setting_with_override(SHADOW_BITS)))
	RenderingServer.directional_soft_shadow_filter_set_quality(shadow_filter(level) as RenderingServer.ShadowQuality)


static func _shift(level: String) -> int:
	return {"low": -1, "high": 1}.get(level, 0)
