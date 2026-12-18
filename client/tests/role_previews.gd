extends RefCounted

static func run(root,ui,rack):
	root.add_child(ui)
	assert(ui.role_previews.size()==8 and ui.team.previews.size()==6)
	assert(ui.role_previews==[ui.inspection,ui.profile.gear]+ui.team.previews)
	# Unity's list allows repeated registrations and removes only the first match.
	var order = ui.role_previews.duplicate()
	ui.add_preview(ui.inspection)
	assert(ui.role_previews==order+[ui.inspection])
	ui.remove_preview(ui.inspection)
	assert(ui.role_previews==order.slice(1)+[ui.inspection])
	ui.remove_preview(ui.inspection)
	ui.remove_preview(ui.inspection)
	assert(ui.role_previews==order.slice(1))
	for panel in ui.role_previews.duplicate():
		ui.remove_preview(panel)
	for panel in order:
		ui.add_preview(panel)
	assert(ui.role_previews==order)
	var view = ui.team.previews[0]
	var data := {"male":true,"skin":{"Head":"h","Armor":"a","Weapon":"1","Mantle":"","Rider":""}}
	var atlas := ImageTexture.create_from_image(Image.create(2,2,false,Image.FORMAT_RGBA8))
	var image:WeakRef = weakref(atlas)
	var poses := [[[0,atlas,[0,0,1,1,0,0],5]],[[0,atlas,[1,0,1,1,0,0],5]]]
	view.show()
	view.update_model(9,data)
	assert(view.waiting_for_pose and not view.frames)
	view.animate(poses)
	view._process(0.25)
	view.update_model(9,data)
	assert(not view.waiting_for_pose and view.frame==1)
	view.hide()
	assert(not view.is_processing())
	view.show()
	assert(view.frame==0)
	# The wardrobe queues one immutable lookup. A late completion from the
	# first change may populate the cache, but cannot replace a newer skin.
	data.skin.Weapon = "2"
	assert(view.skin.Weapon=="1")
	view.update_model(9,data)
	assert(view.waiting_for_pose and view.frames==poses)
	assert(not rack.select(view.skin,view.male,0,"NormalStand"))
	var earlier:Dictionary = rack.take()
	data.skin.Weapon = "3"
	view.update_model(9,data)
	var ready := {"action":"MeleeWNormalStand","parts":{"Armor":{"image":atlas,"frames":{1:{5:[1,0,1,1,0,0]}}}},"order":{"DEFAULT":{"Dirs":{"0":[5.0]}}}}
	rack.complete(earlier,ready)
	assert(earlier.skin.Weapon=="2" and not rack.select(view.skin,view.male,0,"NormalStand"))
	assert(view.frames==poses and view.waiting_for_pose)
	var current:Dictionary = rack.take()
	assert(current.skin.Weapon=="3")
	rack.complete(current,ready)
	var key:String = rack.select(view.skin,view.male,0,"NormalStand")
	assert(key==current.key)
	view.animate(rack.cache[key])
	assert(view.frames.size()==1 and not view.waiting_for_pose and view.frame==0)
	view.update_model(10,data)
	assert(view.waiting_for_pose and not view.frames and not view.material)
	# Clear every surface, including the retained window beneath an inspection.
	ui.inspection.underneath = {"frames":poses}
	for panel in ui.role_previews:
		panel.show()
		panel.update_model(9,data)
		panel.animate(poses)
		assert(panel.frames==poses)
	# Preview panels share immutable poses, never the owner, clock or gear state.
	var owners := {}
	for panel in ui.role_previews:
		assert(not owners.has(panel.get_instance_id()))
		owners[panel.get_instance_id()] = true
		assert(is_same(panel.frames,poses))
		assert(not is_same(panel.skin,data.skin))
	check_local_origins(ui.role_previews,poses,atlas)
	ui.profile.gear._process(0.25)
	assert(ui.profile.gear.frame==1 and ui.inspection.frame==0 and view.frame==0)
	for id in [10,11,12]:
		view.update_model(id,data)
		assert(not view.frames and view.waiting_for_pose)
		view.animate(poses)
		view.release_model()
		view.release_model()
		assert(ui.profile.gear.model_id==9 and ui.profile.gear.frame==1)
		assert(ui.inspection.model_id==9 and ui.inspection.frame==0)
		assert(is_same(ui.inspection.frames,poses) and is_same(ui.profile.gear.frames,poses))
	rack.reset()
	poses = []
	ready = {}
	atlas = null
	assert(image.get_ref())
	ui.release_previews()
	ui.release_previews()
	for panel in ui.role_previews:
		assert(not panel.frames and not panel.skin and not panel.effects and not panel.material)
		assert(not panel.waiting_for_pose and not panel.is_processing() and panel.model_id==-1)
	assert(not image.get_ref() and not ui.inspection.underneath)
	ui.free()
	print("PASS eight role previews, rapid gear changes, identity reuse, visibility and scene cleanup")

static func check_local_origins(panels:Array,poses:Array,atlas):
	# Separate UI panels replace the distant coordinates reserved by the
	# shared preview camera. Each panel fits the union of all idle poses.
	var wide := [[[0,atlas,[0,0,1,1,-7,-8],5]],[[0,atlas,[1,0,1,1,4,2],5]]]
	var bounds := Rect2(-7,-8,12,11)
	var original := {}
	for panel in panels:
		original[panel] = panel.origin
	for panel in panels:
		panel.animate(wide)
		var area:Rect2 = panel.preview_area()
		var fitted := Rect2(panel.origin+bounds.position*panel.scale_factor,bounds.size*panel.scale_factor)
		assert(fitted.get_center().is_equal_approx(area.get_center()))
		assert(fitted.size.x<=area.size.x+0.001 and fitted.size.y<=area.size.y+0.001)
		assert(is_equal_approx(fitted.size.x,area.size.x) or is_equal_approx(fitted.size.y,area.size.y))
		for other in panels:
			if other!=panel:
				assert(other.origin==original[other] and is_same(other.frames,poses))
		panel.animate(poses)
		assert(panel.origin==original[panel])
	print("PASS independent preview centers, animated bounds and unchanged neighboring panels")
