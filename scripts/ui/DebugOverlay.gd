class_name DebugOverlay
extends Control
## Developer-only rendering diagnostics overlay (toggled via F3, hidden during normal play).

const DRAW_MODES: Array[Dictionary] = [
	{"name": "Normal Lit", "mode": Viewport.DEBUG_DRAW_DISABLED},
	{"name": "Albedo / Unshaded", "mode": Viewport.DEBUG_DRAW_UNSHADED},
	{"name": "Lighting Only", "mode": Viewport.DEBUG_DRAW_LIGHTING},
	{"name": "Overdraw", "mode": Viewport.DEBUG_DRAW_OVERDRAW},
	{"name": "Wireframe", "mode": Viewport.DEBUG_DRAW_WIREFRAME},
	{"name": "Surface Normals", "mode": Viewport.DEBUG_DRAW_NORMAL_BUFFER},
	{"name": "Ambient Occlusion", "mode": Viewport.DEBUG_DRAW_SSAO},
]

@onready var stats_label: Label = $Panel/Margin/VBox/StatsLabel
@onready var mode_label: Label = $Panel/Margin/VBox/ModeLabel
@onready var bypass_label: Label = $Panel/Margin/VBox/BypassLabel

var _sub_viewport: SubViewport = null
var _screen_display: TextureRect = null
var _world: OvergrowthWorld = null
var _mode_idx: int = 0
var _bypass_retro: bool = false
var _bypass_water: bool = false
var _bypass_fog: bool = false
var _ai_debug: bool = false
var _accum: float = 0.0


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(sub_viewport: SubViewport, screen_display: TextureRect, world: OvergrowthWorld) -> void:
	_sub_viewport = sub_viewport
	_screen_display = screen_display
	_world = world


func toggle_overlay() -> void:
	visible = not visible
	if _sub_viewport:
		RenderingServer.viewport_set_measure_render_time(_sub_viewport.get_viewport_rid(), visible)
	_refresh_labels()


func cycle_draw_mode() -> void:
	_mode_idx = (_mode_idx + 1) % DRAW_MODES.size()
	if _sub_viewport:
		_sub_viewport.debug_draw = DRAW_MODES[_mode_idx]["mode"]
	_refresh_labels()


func toggle_bypass_retro() -> void:
	_bypass_retro = not _bypass_retro
	if _screen_display and _screen_display.material is ShaderMaterial:
		var mat := _screen_display.material as ShaderMaterial
		mat.set_shader_parameter("retro_enabled", false if _bypass_retro else SettingsManager.retro_enabled)
		_screen_display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if _bypass_retro else (
			CanvasItem.TEXTURE_FILTER_NEAREST if (SettingsManager.texture_filter_nearest and SettingsManager.retro_enabled) else CanvasItem.TEXTURE_FILTER_LINEAR
		)
	_refresh_labels()


func toggle_bypass_water() -> void:
	_bypass_water = not _bypass_water
	if _world and _world.water_mesh_inst and _world.water_mesh_inst.material_override is ShaderMaterial:
		var wmat := _world.water_mesh_inst.material_override as ShaderMaterial
		wmat.set_shader_parameter("debug_disable_effects", _bypass_water)
	_refresh_labels()


func toggle_bypass_fog() -> void:
	_bypass_fog = not _bypass_fog
	if _world and _world.world_env and _world.world_env.environment:
		var env := _world.world_env.environment
		env.fog_enabled = false if _bypass_fog else (SettingsManager.fog_quality >= 1)
		env.volumetric_fog_enabled = false if _bypass_fog else (SettingsManager.fog_quality >= 2)
	_refresh_labels()


func toggle_ai_debug() -> void:
	_ai_debug = not _ai_debug
	_refresh_labels()


func _process(delta: float) -> void:
	if not visible:
		return
	_accum += delta
	if _accum < 0.2:
		return
	_accum = 0.0
	_refresh_labels()


func _refresh_labels() -> void:
	if not stats_label:
		return
	var fps := Engine.get_frames_per_second()
	var cpu_ms := 0.0
	var gpu_ms := 0.0
	var vp_res := Vector2i.ZERO
	if _sub_viewport:
		var rid := _sub_viewport.get_viewport_rid()
		cpu_ms = RenderingServer.viewport_get_measured_render_time_cpu(rid)
		gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(rid)
		vp_res = _sub_viewport.size
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var vram_mb := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / (1024.0 * 1024.0)

	stats_label.text = "FPS: %d | Res: %dx%d\nCPU: %.2f ms | GPU: %.2f ms\nDraws: %d | Prims: %d | VRAM: %.1f MB" % [
		fps, vp_res.x, vp_res.y, cpu_ms, gpu_ms, draws, prims, vram_mb
	]
	mode_label.text = "[F4] Debug Draw: %s" % DRAW_MODES[_mode_idx]["name"]
	bypass_label.text = "[F6] Retro:%s [F7] Water:%s [F8] Fog:%s [F9] AI:%s" % [
		"OFF" if _bypass_retro else "ON",
		"OFF" if _bypass_water else "ON",
		"OFF" if _bypass_fog else "ON",
		"ON" if _ai_debug else "OFF",
	]
	if _ai_debug:
		var ai_lines: PackedStringArray = []
		for e in get_tree().get_nodes_in_group("enemies"):
			if e is EnemyBase:
				ai_lines.append("%s: %s (HP:%d)" % [e.display_name, e.get_state_name(), int(e.health)])
		if not ai_lines.is_empty():
			bypass_label.text += "\n" + " | ".join(ai_lines.slice(0, 4))
