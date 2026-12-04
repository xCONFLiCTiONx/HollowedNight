extends Control
class_name HudController

## Drives subtle living polish on the HollowedNight HUD mockup:
## clean vector status arcs around the vessel astrolabe crest,
## calm breathing on the Sanctuary Spire target reticle, and subtle pip glow.

var _time := 0.0

@onready var _reticle_tex: TextureRect = $WorldTargetAnchor/TargetReticle/ReticleGraphic
@onready var _hull_arc: Control = $MainLayout/TopBar/LeftVesselBlock/VesselCrestPanel/GaugeOverlay
@onready var _pip_container: HBoxContainer = $MainLayout/TopBar/LeftVesselBlock/VesselTextStack/PipRow


func _process(delta: float) -> void:
	_time += delta
	if _reticle_tex:
		var s := 1.0 + sin(_time * 1.35) * 0.018
		_reticle_tex.scale = Vector2(s, s)
		_reticle_tex.modulate.a = 0.72 + sin(_time * 1.35) * 0.12

	if _pip_container:
		var idx := 0
		for child in _pip_container.get_children():
			if child is ColorRect:
				var pulse := 0.78 + 0.22 * sin(_time * 1.8 - float(idx) * 0.55)
				child.modulate.a = pulse
			idx += 1

	if _hull_arc:
		_hull_arc.queue_redraw()
