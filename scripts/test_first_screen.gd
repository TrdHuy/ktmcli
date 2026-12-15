extends SceneTree

const First = preload("res://ui/first_screen.gd")
const Art = preload("res://infra/content/first_screen.gd")
const Prompt = preload("res://ui/client_dialog.gd")
const Dialog = preload("res://app/client_dialog.gd")

func fixture(path:String,with_logo:bool) -> Dictionary:
	var archive := ZIPPacker.new()
	assert(archive.open(path)==OK)
	for key in [Art.BACK,Art.LOGO] if with_logo else [Art.BACK]:
		var image := Image.create(16,8,false,Image.FORMAT_RGB8)
		image.fill(Color.GOLD if key==Art.LOGO else Color.BLACK)
		assert(archive.start_file(key)==OK)
		assert(archive.write_file(image.save_png_to_buffer())==OK)
		assert(archive.close_file()==OK)
	assert(archive.close()==OK)
	return {"size":FileAccess.open(path,FileAccess.READ).get_length(),"sha256":FileAccess.get_sha256(path)}

func _initialize():
	verify.call_deferred()

func verify():
	var path := "user://first-test-"+str(Time.get_ticks_usec())+".zip"
	var screen := First.new()
	root.add_child(screen)
	screen.present(Art.read_pack(path,fixture(path,false)))
	assert(not screen.visible)
	var item := fixture(path,true)
	assert(Art.read_pack(path,{"size":item.size,"sha256":"0".repeat(64)}).is_empty())
	var images := Art.read_pack(path,item)
	assert(DirAccess.remove_absolute(path)==OK)
	screen.present(images)
	assert(screen.visible and screen.backdrop.modulate==Color("ffffe1"))
	screen.present({})
	assert(screen.visible and screen.logo.texture==images[Art.LOGO])
	for view in [Vector2(1920,1080),Vector2(2400,1080),Vector2(1280,720)]:
		screen.layout(view)
		assert(screen.backdrop.size==view)
		var ratio:float = view.y/1080.0
		assert(screen.logo.size.is_equal_approx(Vector2(331,278)*ratio))
		assert(screen.logo.get_rect().get_center().is_equal_approx(view/2-Vector2(0,180)*ratio))
	var prompt := Prompt.new()
	root.add_child(prompt)
	prompt.layout(Vector2(1280,720))
	prompt.present(Dialog.update_resources())
	assert(screen.visible and prompt.visible and prompt.get_index()>screen.get_index())
	assert(prompt.events.is_empty())
	screen.dismiss()
	assert(not screen.visible and not screen.backdrop.texture and not screen.logo.texture)
	screen.free()
	prompt.free()
	print("PASS first screen verified local intro, logo layout, prompt and cache miss")
	quit()
