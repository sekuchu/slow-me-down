class_name PlayerSword
extends Node3D
## Weapon animation manager for the new hand-drawn slash language.
##
## The old 3D sword model is gone. The visible weapon is a first-person hand at
## the bottom edge plus a pixel slash overlay. The hand reaches down to a hilt,
## pulls the cut across the screen, and returns to rest after the attack.

var overlay: SlashOverlay
var _player: PlayerController


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player") as PlayerController
	var layer := CanvasLayer.new()
	layer.name = "SlashLayer"
	layer.layer = 9
	add_child(layer)
	overlay = SlashOverlay.new()
	overlay.name = "SlashOverlay"
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = true
	set_process(true)


func play_light(combo: int) -> void:
	overlay.play_light(combo, _current_gear())


func play_heavy() -> void:
	overlay.play_heavy(_current_gear())


func play_parry() -> void:
	overlay.play_parry()


func play_hitstop() -> void:
	overlay.play_hitstop()


func stop() -> void:
	if overlay != null:
		overlay.stop()


func is_attacking() -> bool:
	return overlay != null and overlay.is_attacking()


func _current_gear() -> int:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerController
	if _player == null:
		return 0
	return _player.current_gear


func _process(_delta: float) -> void:
	if overlay != null:
		overlay.visible = visible
