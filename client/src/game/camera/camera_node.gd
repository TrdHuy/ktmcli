# Cửa của camera, bọc mobile.gd.
extends "contract/camera.gd"

var post := preload("mobile.gd").new()

func _init():
	add_child(post)

func world() -> CanvasLayer:
	return post.world

func configure(quality:int) -> void:
	post.configure(quality)
