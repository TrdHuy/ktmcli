extends RefCounted

static func run(Effects,Updater,Magic):
	var updater = Updater.new()
	updater.texture_profile = ""
	var magic = Magic.new()
	var archive = Effects.new()
	updater.actors.sheets = archive
	var index := {}
	var refs := []
	var clips := []
	for i in 3:
		var digest := str(i).repeat(64)
		var item := {"sha256":digest,"url":"regions/"+digest+".zip","size":42}
		refs.append(item)
		clips.append(archive.remember(digest,{"image":i,"frames":[i]}))
		index[str(i)] = {"Loop":i==0,"PosType":"ground" if i==0 else "special","item":item}
	var row := {"Fly":[refs[0]],"FadeOut":[],"Explode":[refs[0]]}
	for i in 16:
		row.FadeOut.append(refs[1 if i==7 else 2])
		assert(Effects.item(row,"Fly",i)==refs[0])
	for i in 16:
		assert(Effects.item(row,"FadeOut",i)==refs[1 if i==7 else 2])
		assert(Effects.item(row,"Explode",i)==refs[0])
	assert(not Effects.item({"Explode":row.FadeOut},"Explode",0))
	assert(not Effects.aura({"item":refs[1]}) and not Effects.aura(null))
	updater.actors.index = {"auras":index,"spells":{"31":row},"spell-audio":{
		"actors":{"31":{"Fly":"a","FadeOut":"b","Explode":"c"}},
		"clips":{"a":refs[0],"b":refs[1],"c":refs[2]}}}
	for i in 3:
		updater.unit_sounds[refs[i].sha256] = i+1
	assert(not updater.spell_clip(99,"Fly",0) and not updater.spell_clip(99,"Aura",0))
	var aura:Dictionary = updater.spell_clip(0,"Aura",0)
	var blast:Dictionary = updater.spell_clip(31,"Explode",7)
	assert(aura.loop and aura.ground and not aura.has("action"))
	assert(not blast.has("companion") and blast.sound==3 and not blast.has("loop"))
	assert(is_same(archive.lookup(refs[0].sha256).sheet,blast.sheet))
	var key:String = magic.request(31,"Fly",7)
	var job:Dictionary = magic.take()
	magic.complete(job,updater.spell_clip(job.id,job.phase,job.direction))
	var paired:String = magic.request(31,"FadeOut",7)
	assert(not magic.take() and magic.clips[key].sound==1)
	assert(magic.clips[paired].sound==2 and magic.clips[paired].image==1)
	var reverse:Dictionary = updater.spell_clip(31,"FadeOut",6)
	assert(reverse.image==2 and reverse.companion.clip.sound==1)
	assert(not magic.clips[key].has("companion"))
	aura.clear()
	blast.clear()
	reverse.clear()
	clips.clear()
	assert(archive.lookup(refs[0].sha256))
	magic.clear()
	assert(not archive.lookup(refs[0].sha256))
	magic.complete(job,{"image":3,"frames":[1]})
	assert(not magic.clips)
	updater.retire_index()
	assert(not updater.actors.has("sheets"))
	updater.free()
	print("PASS effect sheet sharing, paired phases, independent cues, aura flags and scene release")

static func check_loading(root,Updater,Library,Fixture):
	var path := "user://effect-load-%d.zip"%Time.get_ticks_usec()
	var image := Image.create(2,2,false,Image.FORMAT_RGBA8)
	var item:Dictionary = Fixture.pack(path,{"clip.png":image.save_png_to_buffer(),
		"poses.json":"[[0,0,2,2,0,0]]".to_utf8_buffer()})
	var updater = Updater.new()
	updater.texture_profile = ""
	root.add_child(updater)
	updater.store = Fixture.Cache.new()
	updater.store.paths[item.sha256] = path
	updater.store.cached[item.sha256] = true
	for web in [false,true]:
		for editor in [false,true]:
			updater.retire_index()
			updater.animations = Library.new(web,editor)
			updater.actors.index.auras = {"9":{"Loop":true,"PosType":"ground","item":item}}
			# The frame counter can advance after process_frame listeners run.
			# Observe the actual boundary awaited by the loader.
			var frames := [0]
			var observe := func(): frames[0] += 1
			root.get_tree().process_frame.connect(observe)
			var first:Dictionary = await updater.spell_clip(9,"Aura",0)
			assert(first.loop and first.ground and first.frames.size()==1)
			root.get_tree().process_frame.disconnect(observe)
			assert(frames[0]==int(web and not editor))
			var cached:Dictionary = updater.spell_clip(9,"Aura",0)
			assert(is_same(first.sheet,cached.sheet))
	updater.retire_index()
	updater.animations = Library.new(true,false)
	updater.actors.index.auras = {"9":{"Loop":true,"PosType":"ground","item":item}}
	var batch:Dictionary = updater.actors
	root.get_tree().process_frame.connect(updater.retire_index,CONNECT_ONE_SHOT)
	assert(not await updater.spell_clip(9,"Aura",0))
	assert(not batch.index and not updater.actors.has("sheets"))
	await check_units_and_spells(root,updater,Library,Fixture,item,path)
	updater.free()
	assert(DirAccess.remove_absolute(path)==OK)
	print("PASS effect bundle native, editor, browser, cache hit and scene retirement")

# A scene can contain multiple directions or actor IDs aliased to one
# sheet. Reusing the texture must not copy the first playback's cue.
static func check_units_and_spells(root,updater,Library,Fixture,item:Dictionary,path:String):
	var sample := AudioStreamWAV.new()
	sample.data = PackedByteArray([1,2,3,4])
	var wav := path+".wav"
	assert(sample.save_to_wav(wav)==OK)
	var sounds := path+".sound.zip"
	var cue:Dictionary = Fixture.pack(sounds,{"cue.wav":FileAccess.get_file_as_bytes(wav)})
	assert(DirAccess.remove_absolute(wav)==OK)
	updater.store.paths[cue.sha256] = sounds
	updater.store.cached[cue.sha256] = true
	updater.voice_index = {"actors":{"7":{"normalstand1":"stand"}},"clips":{"stand":cue}}
	var units := {"keys":{"7":"shared","8":"shared"},"clips":{"shared":[item]}}
	var frames := [0]
	var observe := func(): frames[0] += 1
	root.get_tree().process_frame.connect(observe)
	for web in [false,true]:
		for editor in [false,true]:
			updater.animations = Library.new(web,editor)
			var expected := 2 if web and not editor else 0 # One sheet, one cue.
			updater.retire_index()
			updater.unit_sounds.clear()
			updater.actors.index.normalstand1 = units
			frames[0] = 0
			var first:Dictionary = await updater.unit_clip("7",0,"NormalStand")
			assert(first.sound and frames[0]==expected)
			frames[0] = 0
			var peer:Dictionary = await updater.unit_clip("8",6,"NormalStand")
			assert(frames[0]==0 and peer.image==first.image and not peer.sound and first.sound)
			first.clear()
			assert(peer.image)
			for phase in ["Fly","FadeOut","Explode"]:
				updater.retire_index()
				updater.unit_sounds.clear()
				updater.actors.index = {"spells":{"5":{phase:[item]}},"spell-audio":{
					"actors":{"5":{phase:"sound"}},"clips":{"sound":cue}}}
				frames[0] = 0
				var shot:Dictionary = await updater.spell_clip(5,phase,2)
				assert(shot.image!=peer.image and shot.sound and frames[0]==expected)
				frames[0] = 0
				var repeat:Dictionary = await updater.spell_clip(5,phase,3)
				assert(shot.image==repeat.image and shot.sound==repeat.sound and frames[0]==0)
	root.get_tree().process_frame.disconnect(observe)
	updater.animations = Library.new(true,false)
	for kind in ["unit","spell"]:
		updater.retire_index()
		var batch:Dictionary = updater.actors
		batch.index = {"normalstand1":units,"spells":{"5":{"Fly":[item]}}}
		root.get_tree().process_frame.connect(updater.retire_index,CONNECT_ONE_SHOT)
		if kind=="unit":
			assert(not await updater.unit_clip("7",0,"NormalStand"))
		else:
			assert(not await updater.spell_clip(5,"Fly",0))
		assert(not batch.index and batch.gate.pending==0 and not updater.actors.index)
	assert(DirAccess.remove_absolute(sounds)==OK)
	print("PASS monster and three projectile phases, sheet and cue load modes, warm aliases and scene cancellation")
