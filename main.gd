extends Node
## Cozy shaders: unified Cozy look for Zenith (add-on API 1.5+, api.shaders).
## Combines Pastel (Natural, Sakura, Warm Storybook, Airy Sky) and Vibrant Cartoon
## into one customizable Cozy look with presets, adjustable contours, grazing sky
## rim-light, warm/cool toning, Cozy skybox, and ambient petals & fireflies.

const LOOK_COZY := "cozy-shaders/cozy"
const CozyParticles := preload("scripts/cozy_particles.gd")

const PRESET_SLIDER_KEYS := [
	"lighting_mode",
	"contour_strength",
	"rim_strength",
	"brightness",
	"contrast",
	"saturation",
	"warm_sun",
	"cool_shadow",
	"bloom",
	"haze",
	"sunset",
	"particles",
]

const PALETTES := {
	"natural": {
		"ambient": Color(1.0, 1.0, 1.0),
		"ambient_amt": 0.0,
		"env_tint": Color(1.0, 1.0, 1.0),
		"env_tint_strength": 0.0,
		"sky_horizon": Color(0.84, 0.96, 1.0),
		"night": Color(0.56, 0.68, 0.96),
		"lighting_mode": "soft",
		"contour_strength": 0.40,
		"rim_strength": 0.0,
		"brightness": 1.04,
		"contrast": 1.0,
		"saturation": 1.12,
		"warm_sun": 0.0,
		"cool_shadow": 0.0,
		"bloom": 0.0,
		"haze": 0.0,
		"sunset": 0.0,
		"particles": 1.0,
	},
	"sakura": {
		"ambient": Color(1.0, 0.91, 0.95),
		"ambient_amt": 0.12,
		"env_tint": Color(1.0, 0.72, 0.86),
		"env_tint_strength": 0.48,
		"sky_horizon": Color(1.0, 0.82, 0.92),
		"night": Color(0.66, 0.62, 0.92),
		"lighting_mode": "soft",
		"contour_strength": 0.40,
		"rim_strength": 0.0,
		"brightness": 1.04,
		"contrast": 1.0,
		"saturation": 1.12,
		"warm_sun": 0.0,
		"cool_shadow": 0.0,
		"bloom": 0.0,
		"haze": 0.0,
		"sunset": 0.0,
		"particles": 1.0,
	},
	"warm": {
		"ambient": Color(1.0, 0.95, 0.88),
		"ambient_amt": 0.10,
		"env_tint": Color(1.0, 0.86, 0.72),
		"env_tint_strength": 0.36,
		"sky_horizon": Color(1.0, 0.90, 0.80),
		"night": Color(0.60, 0.66, 0.92),
		"lighting_mode": "soft",
		"contour_strength": 0.40,
		"rim_strength": 0.0,
		"brightness": 1.04,
		"contrast": 1.0,
		"saturation": 1.12,
		"warm_sun": 0.0,
		"cool_shadow": 0.0,
		"bloom": 0.0,
		"haze": 0.0,
		"sunset": 0.0,
		"particles": 1.0,
	},
	"cool": {
		"ambient": Color(0.92, 0.97, 1.0),
		"ambient_amt": 0.10,
		"env_tint": Color(0.80, 0.92, 1.0),
		"env_tint_strength": 0.36,
		"sky_horizon": Color(0.82, 0.95, 1.0),
		"night": Color(0.54, 0.70, 0.98),
		"lighting_mode": "soft",
		"contour_strength": 0.40,
		"rim_strength": 0.0,
		"brightness": 1.04,
		"contrast": 1.0,
		"saturation": 1.12,
		"warm_sun": 0.0,
		"cool_shadow": 0.0,
		"bloom": 0.0,
		"haze": 0.0,
		"sunset": 0.0,
		"particles": 1.0,
	},
	"cartoon": {
		"ambient": Color(0.50, 0.78, 1.0),
		"ambient_amt": 0.45,
		"env_tint": Color(1.0, 1.0, 1.0),
		"env_tint_strength": 0.0,
		"sky_horizon": Color(0.54, 0.88, 0.99),
		"night": Color(0.48, 0.68, 0.98),
		"lighting_mode": "angled",
		"contour_strength": 0.0,
		"rim_strength": 0.45,
		"brightness": 1.0,
		"contrast": 1.08,
		"saturation": 1.12,
		"warm_sun": 0.25,
		"cool_shadow": 0.30,
		"bloom": 0.50,
		"haze": 0.50,
		"sunset": 0.80,
		"particles": 0.0,
	},
}

var api
var _registered_cozy: Dictionary = {}
var _particles
var _applying_preset := false


func addon_start(a) -> void:
	api = a
	if api.get("level") == null or float(api.level) < 1.5:
		api.note("needs Zenith's add-on API 1.5 (api.shaders, a look's sunrise and sunset)")
		return
	var s = api.settings
	s.add("palette", "choice", "natural", "Preset", {"section": "Style",
		"choices": [
			["Cozy Pastel", "natural"],
			["Sakura", "sakura"],
			["Warm Storybook", "warm"],
			["Airy Sky", "cool"],
			["Vibrant Cartoon", "cartoon"],
		],
		"note": "Chooses the overall mood and resets Cozy sliders to match; fine-tune anything below."})
	s.add("strength", "number", 1.0, "Effect strength", {"min": 0.0, "max": 1.35, "step": 0.05, "section": "Style",
		"note": "Overall blend of the Cozy pass."})
	s.add("contour_strength", "number", 0.40, "Soft contours", {"min": 0.0, "max": 1.0, "step": 0.05, "section": "Style",
		"note": "Thin depth contours around machines, belts and items."})
	s.add("rim_strength", "number", 0.0, "Sky rim light", {"min": 0.0, "max": 1.0, "step": 0.05, "section": "Style",
		"note": "Soft sky-coloured grazing rim glow on beveled 3D edges."})
	s.add("smooth_amount", "number", 0.0, "Optional fine smoothing", {"min": 0.0, "max": 1.0, "step": 0.05, "section": "Style",
		"note": "Off (0.0) keeps ground sharp; raise slightly for a softer 1px painted finish."})

	s.add("brightness", "number", 1.04, "Brightness", {"min": 0.8, "max": 1.35, "step": 0.02, "section": "Colour & Atmosphere",
		"note": "Gentle daylight lift while keeping shadows grounded."})
	s.add("contrast", "number", 1.0, "Contrast", {"min": 0.8, "max": 1.4, "step": 0.02, "section": "Colour & Atmosphere",
		"note": "Smooth midtone S-curve keeping shadows rich and highlights crisp."})
	s.add("saturation", "number", 1.12, "Saturation", {"min": 0.7, "max": 1.7, "step": 0.04, "section": "Colour & Atmosphere",
		"note": "Clean colour richness without clipping."})
	s.add("warm_sun", "number", 0.0, "Warm sunlight tint", {"min": 0.0, "max": 0.8, "step": 0.05, "section": "Colour & Atmosphere",
		"note": "Golden sunlight warmth across lit surfaces and highlights."})
	s.add("cool_shadow", "number", 0.0, "Cool cobalt shadows", {"min": 0.0, "max": 0.8, "step": 0.05, "section": "Colour & Atmosphere",
		"note": "Crisp sky-blue / cobalt tint in shaded areas."})
	s.add("bloom", "number", 0.0, "Soft glow", {"min": 0.0, "max": 1.5, "step": 0.05, "section": "Colour & Atmosphere",
		"note": "Gentle glow on lamps, fire, lasers and bright specular glints."})
	s.add("haze", "number", 0.0, "Aerial haze", {"min": 0.0, "max": 1.5, "step": 0.05, "section": "Colour & Atmosphere",
		"note": "Clean sky-blue aerial perspective across the far horizon."})
	s.add("skybox", "bool", true, "Cozy skybox", {"section": "Colour & Atmosphere",
		"note": "Painterly daytime clouds and twinkling starry night skies with shooting stars."})
	s.add("particles", "number", 1.0, "Ambient petals & fireflies", {"min": 0.0, "max": 1.5, "step": 0.05, "section": "Colour & Atmosphere",
		"note": "Drifting blossoms/pollen by day and glowing fireflies at night."})

	s.add("lighting_mode", "choice", "soft", "Sun & shadow style", {"section": "Lighting",
		"choices": [
			["Soft daylight (Cozy)", "soft"],
			["Angled sun & sunset (Cartoon)", "angled"],
			["Overhead contact (minimal shadows)", "overhead_flat"],
		],
		"note": "Soft daylight casts clean, gentle shadows across buildings and trees; Angled casts richer comic-style daylight shadows with sunset; Overhead hides cast shadows directly under objects."})
	s.add("sunset", "number", 0.0, "Sunrise and sunset", {"min": 0.0, "max": 1.0, "step": 0.05, "section": "Lighting",
		"note": "Warm golden-hour transitions at dawn and dusk."})
	s.add("ao", "bool", true, "Ambient occlusion", {"section": "Lighting",
		"note": "Soft ambient occlusion and contact shadows in crevices and beneath machines, belts, and trees."})

	_mount_particles()

	var on_change := func(id: String, _v: Variant) -> void:
		if _applying_preset:
			return
		if id == "palette":
			_apply_preset_defaults(str(s.value("palette")))
		if id == "palette" or id != "particles":
			_register()
		if _particles != null and float(s.value("particles")) <= 0.005:
			_particles.clear()
	s.changed.connect(on_change)
	_register()

	var on_start := func() -> void:
		if _particles != null:
			_particles.set_process(true)
	api.game_started.connect(on_start)

	var on_end := func() -> void:
		if _particles != null:
			_particles.clear()
	api.game_ended.connect(on_end)

	if api.in_game():
		on_start.call()

	if api.shaders.has_method("switched_on") and api.shaders.switched_on():
		api.shaders.use_look(LOOK_COZY)  # just switched on: over any look, which comes back when it is switched off
		return
	var cur: String = str(api.shaders.current_look()) if api.shaders.has_method("current_look") else ""
	if not cur.contains("/") or cur.begins_with("cozy-shaders/") or cur.begins_with("stylized-shaders/"):
		if cur != LOOK_COZY:
			api.shaders.use_look(LOOK_COZY)


func _apply_preset_defaults(pal_id: String) -> void:
	var pal: Dictionary = PALETTES.get(pal_id, PALETTES["natural"])
	var s = api.settings
	_applying_preset = true
	for key: String in PRESET_SLIDER_KEYS:
		if pal.has(key):
			s.set_value(key, pal[key])
	_applying_preset = false


func _mount_particles() -> void:
	_cleanup_particles()
	_particles = CozyParticles.new()
	add_child(_particles)
	_particles.setup(api)


func _cleanup_particles() -> void:
	if _particles != null:
		if is_instance_valid(_particles):
			_particles.cleanup()
			if _particles.get_parent() == self:
				remove_child(_particles)
			_particles.queue_free()
		_particles = null


func addon_stop() -> void:
	_cleanup_particles()
	_registered_cozy.clear()


func _exit_tree() -> void:
	_cleanup_particles()
	_registered_cozy.clear()


func _register() -> void:
	var s = api.settings
	var pal_id: String = str(s.value("palette"))
	var pal: Dictionary = PALETTES.get(pal_id, PALETTES["natural"])
	var ao: bool = bool(s.value("ao"))
	var skybox_on: bool = bool(s.value("skybox"))
	var bloom: float = float(s.value("bloom"))
	var haze: float = float(s.value("haze"))
	var sunset: float = float(s.value("sunset"))
	var mode := str(s.value("lighting_mode"))
	var angled := mode == "angled"
	var overhead := mode == "overhead_flat"

	var ambient_col: Color = pal["ambient"]
	var ambient_amt: float = float(pal["ambient_amt"])
	var env_tint_col: Color = pal["env_tint"]
	var env_tint_str: float = float(pal["env_tint_strength"])
	var sky_horizon_col: Color = pal["sky_horizon"]
	var night_col: Color = pal["night"]

	var env_cfg := {
		"glow_enabled": bloom > 0.0,
		"glow_intensity": 0.45 * bloom,
		"glow_strength": 0.95,
		"glow_hdr_threshold": 1.3,
		"glow_bloom": 0.04 * bloom,
		"glow_blend_mode": Environment.GLOW_BLEND_MODE_SOFTLIGHT,
		"fog_enabled": haze > 0.0,
		"fog_light_color": Color(0.56, 0.82, 0.98),
		"fog_density": 0.0006 * haze,
		"fog_aerial_perspective": 0.6,
		"ssao_enabled": ao,
		"ssao_radius": 1.6 if angled else (0.95 if overhead else 1.45),
		"ssao_intensity": 2.4 if angled else (3.0 if overhead else 2.8),
		"ssao_power": 1.8 if angled else (2.1 if overhead else 1.9),
		"ssao_detail": 0.35 if angled else (0.30 if overhead else 0.45),
		"ssao_light_affect": 0.65 if angled else 0.85,
		"ssao_ao_channel_affect": 1.0,
		"ambient_light_source": Environment.AMBIENT_SOURCE_SKY,
		"ambient_light_sky_contribution": 0.0,
	}

	var cozy_look := {
		"name": "Cozy",
		"description": "Cozy look combining Pastel & Cartoon presets, adjustable contours, grazing sky rim-light, warm/cool toning, Cozy skybox, and ambient petals & fireflies (Cozy shaders add-on).",
		"model_pack": "Cozy",
		"ui_skin": "cozy",
		"tonemap": Environment.TONE_MAPPER_FILMIC if angled else Environment.TONE_MAPPER_LINEAR,
		"exposure": 1.08 if angled else 1.0,
		"white": 1.3 if angled else 1.0,
		"sun_energy": 1.55 if angled else (0.75 if overhead else 1.40),
		"ambient_energy": 0.55 if angled else (0.95 if overhead else 0.55),
		"ambient_energy_lit": 0.88 if angled else (1.25 if overhead else 0.78),
		"ambient_tint": ambient_col,
		"ambient_tint_amount": ambient_amt,
		"fill_light": 0.30 if (angled or overhead) else 0.26,
		"ground_specular": 0.0,
		"roughness_min": 0.35 if angled else 0.90,
		"pbr_metal": 0.35 if angled else 0.0,
		"texture_metal": 0.15 if angled else 0.0,
		"ao_direct": 0.85 if angled else 1.0,
		"factorio_lut": false,
		"twilight": sunset,
		"own_clouds": not skybox_on,
		"shadow_edge": 0.032 if angled else (0.07 if overhead else 0.038),
		"sun": {
			"light_angular_distance": 0.0,
			"shadow_opacity": 0.90 if angled else (0.65 if overhead else 0.92),
			"light_specular": 0.85 if angled else 0.0,
		},
		"environment": env_cfg,
		"passes": [{
			"shader": "shaders/pastel_grade.gdshader",
			"params": {
				"strength": float(s.value("strength")),
				"smooth_amount": float(s.value("smooth_amount")),
				"contour_strength": float(s.value("contour_strength")),
				"rim_strength": float(s.value("rim_strength")),
				"rim_color": Color(0.68, 0.90, 1.0),
				"brightness": float(s.value("brightness")),
				"contrast": float(s.value("contrast")),
				"saturation": float(s.value("saturation")),
				"vibrance": 0.22,
				"warm_sun": float(s.value("warm_sun")),
				"cool_shadow": float(s.value("cool_shadow")),
				"env_tint": env_tint_col,
				"env_tint_strength": env_tint_str,
				"night_tint": night_col,
				"skybox": 1.0 if skybox_on else 0.0,
				"sky_horizon_tint": sky_horizon_col,
			},
		}],
	}
	if angled:
		cozy_look["sun_noon_yaw"] = -135.0
	elif overhead:
		cozy_look["sun_angle"] = Vector2(-84.0, -112.0)
	else:
		cozy_look["sun_angle"] = Vector2(-46.0, -112.0)

	if _registered_cozy != cozy_look:
		_registered_cozy = cozy_look.duplicate(true)
		api.shaders.add_look(LOOK_COZY, cozy_look)
