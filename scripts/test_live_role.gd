# Nhân vật chuyển động ở màn chọn và tạo: đọc từ gói, phát theo đồng hồ, và gói cũ vẫn lật khung như trước.
extends SceneTree

const Loader = preload("res://src/infra/content/asset_loader.gd")
const LiveRole = preload("res://src/ui/account/live_role.gd")
const TABLE := {"frame":[-3,-3,14,14],"body":[0,0,8,8],"charm":[2,2,4,4],"field":[0,0,8,8],"grid":[2,2],
	"center":[4,7],"foot":[4,8],"height":8,"reveal":1.4,"loop":3,"stand":710,"base":234}

func _initialize():
	verify.call_deferred()

func pack(name:String,files:Dictionary) -> String:
	var path := "user://live-role-%s-%d.zip"%[name,OS.get_process_id()]
	var zip := ZIPPacker.new()
	assert(zip.open(path)==OK)
	for key in files:
		zip.start_file(key)
		zip.write_file(files[key])
		zip.close_file()
	zip.close()
	return path

func files(live:bool) -> Dictionary:
	var image := Image.create_empty(8,8,false,Image.FORMAT_RGBA8).save_png_to_buffer()
	var clip := {"frames":[[0,0,8,8,-8,-24]],"start":0,"stop":1,"scale":1,"first":4.0,"repeat":2.0}
	var result := {"role_intro.json":JSON.stringify([clip,clip]).to_utf8_buffer(),"role_intro_0.png":image,"role_intro_1.png":image}
	for sex in 2 if live else 0:
		var key := "role_intro_live_%d"%sex
		var field := PackedByteArray()
		field.resize((2*2+8)*2*8)
		result.merge({key+".json":JSON.stringify(TABLE).to_utf8_buffer(),key+".bin":field,
			key+"_body.png":image,key+"_charm.png":image,key+"_noise.png":image})
	return result

func verify():
	var loader = Loader.new()
	var fresh := pack("moi",files(true))
	var art:Dictionary = loader.roster_art(fresh)
	assert(art.clips.size()==2 and art.sheets.size()==2 and art.clips[0].waves.size()==4)
	assert(art.clips[0].waves[2].get_width()==4 and art.clips[0].waves[0].get_width()==2)
	# Gói cũ, hoặc dữ liệu mới hỏng ở một nhân vật, thì cả hai lật khung như trước.
	var spoiled := [files(false)]
	for change in [["role_intro_live_1.bin",PackedByteArray([1,2])],["role_intro_live_0_body.png",PackedByteArray()],
			["role_intro_live_1.json","{}".to_utf8_buffer()],["role_intro_live_0.json",JSON.stringify(TABLE.merged({"loop":0},true)).to_utf8_buffer()],
			["role_intro_live_0.json",JSON.stringify(TABLE.merged({"grid":[2.5,2]},true)).to_utf8_buffer()]]:
		var broken := files(true)
		broken[change[0]] = change[1]
		spoiled.append(broken)
	for i in spoiled.size():
		var path := pack("cu%d"%i,spoiled[i])
		var old:Dictionary = loader.roster_art(path)
		assert(old.clips[0].has("frames") and old.clips[1].has("frames"),"gói %d không quay về bản lật khung"%i)
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(fresh)
	check_clock(art.clips[0])
	check_model(art)
	print("PASS live role packs, clock, selection, hiding and fallback")
	quit()

func check_clock(data:Dictionary):
	for rate in [30,60,90,120,144]:
		var role := LiveRole.new()
		root.add_child(role)
		role.start(data)
		var laps := []
		var passed := 0.0
		var last := 0.0
		while laps.size()<3:
			role._process(1.0/rate)
			passed += 1.0/rate
			if role.time<last:
				laps.append(passed)
			last = role.time
		assert(absf(laps[0]-4.4)<=1.0/rate+0.0001 and absf(laps[2]-laps[1]-3)<0.0001 and absf(laps[1]-laps[0]-3)<0.0001)
		assert(not role.petals.visible)
		role._process(1000)
		assert(role.time>=1.4 and role.time<4.4)
		role.free()

func check_model(art:Dictionary):
	var holder := Node2D.new()
	root.add_child(holder)
	var model := preload("res://src/ui/account/role_intro.gd").new()
	holder.add_child(model)
	model.activate(art.clips[0],art.sheets[0])
	assert(model.visible and model.live.visible and model.live.is_processing() and not model.texture)
	model.layout()
	var view := root.get_visible_rect().size
	var ratio := minf(view.x/2230,view.y/1080)
	assert(model.live.global_position.distance_to(Vector2(view.x/2,view.y*846/1080))<0.01)
	assert(is_equal_approx(model.live.global_scale.y,710.0/8*ratio))
	# Màn 16:10: chân vẫn ở đúng chỗ đó trên nền.
	model.live.place(Vector2(2230,1394),1.0)
	assert(is_equal_approx(model.live.position.y/1394,846.0/1080))
	model.layout()
	# Chọn lại đúng nhân vật đó thì không phát lại từ đầu; đổi nhân vật thì có.
	model.live.seek(2)
	model.activate(art.clips[0],art.sheets[0])
	assert(model.live.time==2)
	model.activate(art.clips[1],art.sheets[1])
	assert(model.live.time==0 and is_same(model.live.data,art.clips[1]))
	model.live.seek(2)
	holder.hide()
	assert(not model.live.is_processing())
	holder.show()
	assert(model.live.time==0 and model.live.is_processing())
	var clip := {"frames":[[0,0,8,8,-8,-24]],"start":0,"stop":1,"scale":1,"first":4.0,"repeat":2.0}
	model.activate(clip,art.sheets[0])
	assert(model.visible and model.is_processing() and model.texture and not model.live.visible and not model.live.data)
	model.activate(art.clips[0],art.sheets[0])
	assert(not model.texture and not model.is_processing() and model.live.visible)
	model.stop()
	assert(not model.visible and not model.live.visible and not model.live.data)
	assert(not model.live.paint.get_shader_parameter("body"))
	holder.free()
