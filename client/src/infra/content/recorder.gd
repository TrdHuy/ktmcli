# Cửa của micro và tin nhắn thoại.
extends "contract/recorder.gd"

var device := preload("voice_recorder.gd").new()

func _init():
	add_child(device)

func record() -> bool:
	return device.record()

func recording() -> bool:
	return device.recording

func interrupted() -> bool:
	return device.recording and not device.input

func stop() -> bool:
	return device.stop_recording()

func result() -> PackedByteArray:
	return device.result_data.duplicate()

func preview() -> void:
	device.preview()

func play(audio:PackedByteArray) -> void:
	device.play(audio)

func release() -> void:
	device.release()
