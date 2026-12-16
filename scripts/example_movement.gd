# Standalone post-processing example, outside the exported game.
extends Node3D

@export var velocity := Vector3.ZERO

func _process(delta:float):
	global_position += velocity*delta
