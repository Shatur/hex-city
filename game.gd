extends Node


func _ready() -> void:
	$World/Player.camera_rig = $PixelView.camera_rig
