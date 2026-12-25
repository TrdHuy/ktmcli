extends "res://app/check.gd"

func _initialize():
	check_frame_limits()
	check_packet_contract(OS.get_cmdline_user_args()[0])
	check_resource_slices()
	var service := preload("res://src/infra/network/driver/voice_service.gd").new()
	preload("res://tests/voice_protocol.gd").check(service,preload("res://src/infra/network/driver/proto.gd"))
	service.free()
	print("PASS baseline frames, DTOs and voice IDs")
	quit()
