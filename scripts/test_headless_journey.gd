extends SceneTree

func _initialize():
	verify.call_deferred()

func verify():
	var args := OS.get_cmdline_user_args()
	assert(args.size()==4 and OS.get_user_data_dir().begins_with(args[3]+"/"))
	await preload("journey_fixture.gd").play(self,int(args[0]),int(args[1]),args[2]=="resume")
	print("backend-journey=PASS")
	quit()
