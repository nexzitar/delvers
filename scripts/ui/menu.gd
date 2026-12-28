extends Control

const Lettering = preload("res://scripts/camp/camp_lettering.gd")
# Load the camp UI with the menu to keep the handoff clear of that disk read.
const CAMP_SCENE = preload("res://scenes/camp/camp.tscn")

@onready var stage = $Stage
@onready var hanging_sign = $UI/HangingSign

var _sway_time := randf() * 100.0
var _last_sway_direction := 0
var _transitioning := false

func _ready():
	Lettering.menu($UI)
	UiSounds.wire_buttons(self)

func _process(delta):

	_sway_time += delta

	# Two slow sine waves give the sign a lazy, irregular swing.
	var angle = (
		1.7 * sin(_sway_time * 0.8)
		+ 0.5 * sin(_sway_time * 2.1)
	)
	hanging_sign.rotation_degrees = angle

	_maybe_creak(angle)

func _maybe_creak(angle):

	# The rope creaks near the swing's turning points.
	var direction = 1 if angle > hanging_sign.get_meta("prev_angle", 0.0) else -1
	hanging_sign.set_meta("prev_angle", angle)

	if direction != _last_sway_direction:
		_last_sway_direction = direction
		if randf() < 0.4:
			UiSounds.creak()

func _on_enter_pressed():

	if _transitioning:
		return
	_transitioning = true

	var transition = stage.transition_to_camp(1.0)
	transition.tween_property($UI/Logo, "modulate:a", 0.0, 0.7)
	transition.tween_property(hanging_sign, "modulate:a", 0.0, 0.7)
	transition.tween_property($UI/ColorRect, "color:a", 0.0, 0.7)

	await transition.finished

	var camp = CAMP_SCENE.instantiate()
	camp.take_stage(stage)
	SceneFlow.change_to(camp)

func _on_settings_pressed():
	if not _transitioning:
		$UI/SettingsPanel.open()

func _on_exit_pressed():
	if not _transitioning:
		get_tree().quit()
