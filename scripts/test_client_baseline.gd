extends "res://check.gd"

func _initialize():
	check_frame_limits()
	check_packet_contract(OS.get_cmdline_user_args()[0])
	print("PASS baseline frame and DTO fixtures")
	quit()
