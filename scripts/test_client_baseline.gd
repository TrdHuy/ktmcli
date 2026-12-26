extends "reference/network.gd"

func _initialize():
	check_packet_contract(OS.get_cmdline_user_args()[0])
	var service := preload("res://src/infra/network/voice_service.gd").new()
	preload("res://tests/voice_protocol.gd").check(service,preload("res://src/infra/network/proto.gd"))
	service.free()
	print("PASS baseline DTOs and voice IDs")
	quit()
