extends SceneTree

# Hơn 24 dáng nhân vật cùng hiện thì không dáng nào bị bỏ rồi nạp lại, và rời chỗ đông thì bộ nhớ được trả (KiemTheMobile#364).
const Field = preload("res://src/game/field.gd")
const Updater = preload("res://src/infra/content/updater.gd")
const Loader = preload("res://src/infra/content/asset_loader.gd")
const TRIAL := {"actors":0,"window":[]}
const LOAD_FRAMES := 2
var game
var asked := []
var loads := 0
var tick := 0
var failures := 0

func _initialize():
	verify.call_deferred()

func check(good:bool,what:String):
	if not good:
		failures += 1
		print("SCRIPT ERROR ",what)

func sheet() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))

func body(key:String) -> Dictionary:
	return {"count":1,"period":100,"poses":range(8).map(func(_i): return [[0,0,8,8,0,0]]),"key":key}

func build():
	game = Field.new()
	root.add_child(game)
	game.visuals = {"parts":{"MaleWeapon":{"0":"kongshou"},"MaleArmor":{"0":"armor00"},"MaleHead":{"0":"helm00"}}}
	game.tables = {"maps":{},"rules":{}}
	var art := {}
	for key in ["FreeNormalStand","FreeWalk","FreeRun","MeleeWNormalStand","MeleeWRun"]:
		for sex in ["","Female-"]:
			game.clips[sex+key] = body(sex+key)
			art[sex+key] = sheet()
	game.base_clips = game.clips.duplicate()
	game.stage.load_art(art,game.clips,game.base_clips)
	enter("playing")

func enter(phase:String):
	game.session({"phase":phase,"local_id":1,"spawn":Vector2(400,400),"direction":0,"name":"QA","goods":[],"vitals":{"sex":0}})
	game.alive = true

func skin(armor:String) -> Dictionary:
	return {"Armor":armor,"Head":"helm","Weapon":"blade","Mantle":"","Rider":"","IsRiding":false}

func join(count:int):
	for i in count:
		game.update_player({"peer":1000+i,"spawn":Vector2(380+i%10*4,380+i/10*4),"direction":i%8,"name":"","sex":i%2,"speed":0,"hp":100})
		game.players[1000+i].skin = skin("armor%d"%i)

func art(request:Dictionary) -> Dictionary:
	return {"action":request.action,"order":{"DEFAULT":{"Dirs":{str(request.direction):[5.0]}}},
		"parts":{"Armor":{"image":sheet(),"frames":{0:{5:[0,0,8,8,0,0]}}}}}

func frame():
	tick += 1
	for row in asked.filter(func(row): return row[1]<=tick):
		game.wardrobe.complete(row[0],art(row[0]))
	asked = asked.filter(func(row): return row[1]>tick)
	game.advance(0.016,TRIAL,0.0)
	var request:Dictionary = game.wardrobe.take()
	if request:
		loads += 1
		asked.append([request,tick+LOAD_FRAMES])
	game.stage.render(game.state)

func missing() -> int:
	return game.players.size()-game.state.players.size()

func plain() -> int:
	return game.state.players.filter(func(row): return row.has("player")).size()

# Lùi lần dùng cuối của mọi dáng, như đã qua chừng đó thời gian mà không ai hỏi tới.
func age(ms:int):
	for key in game.wardrobe.used:
		game.wardrobe.used[key] -= ms

func crowd(count:int):
	build()
	join(count)
	for i in 1200:
		frame()
	check(missing()==0 and plain()==0,"%d dáng: %d người chưa hiện, %d người mặc đồ dựng sẵn"%[count,missing(),plain()])
	var before := loads
	for i in 600:
		frame()
	check(loads==before,"%d dáng đứng yên: còn %d lượt nạp trong 600 khung"%[count,loads-before])

# Mọi người đổi hướng và ra đòn: không khung nào thiếu người.
func turn():
	var gone := 0
	for i in 600:
		if i%100==0:
			for id in game.players:
				var peer:Dictionary = game.players[id]
				peer.motion.facing = (peer.motion.facing+1)%8
				if id%3==i/100%3:
					peer.combat_pose.play("NormalAttack",peer.motion.facing,0.7)
		frame()
		gone += missing()
	check(gone==0,"đổi hướng: %d lượt người biến mất"%gone)

func leave():
	var rack = game.wardrobe
	for id in game.players.keys():
		game.update_player({"peer":id,"leave":true})
	age(60000)
	rack.trimmed = -60000
	frame()
	check(rack.cache.size()<=rack.SPARE,"rời chỗ đông: còn giữ %d dáng"%rack.cache.size())
	check(rack.bytes==rack.cache.size()*(rack.POSE_COST+256),"rời chỗ đông: tính ra %d byte cho %d dáng"%[rack.bytes,rack.cache.size()])

func change_map():
	var rack = game.wardrobe
	var mine:Dictionary = skin("mine")
	rack.select(mine,true,0,"NormalStand")
	for i in 5:
		frame()
	check(rack.select(mine,true,0,"NormalStand")!="","dáng của mình")
	enter("loading_region")
	enter("playing")
	check(rack.cache.size()==1 and rack.select(mine,true,0,"NormalStand")!="","đổi bản đồ: chỉ giữ dáng của mình, đang có %d"%rack.cache.size())
	rack.reset()
	check(rack.bytes==0 and not rack.sheets and not rack.contents and not rack.used and not rack.own,"rời nhân vật thì trả hết")

# Vượt trần: người ngoài sức chứa hiện thân dựng sẵn, không nạp đi nạp lại, nhân vật của mình vẫn có hình.
func overflow():
	build()
	var rack = game.wardrobe
	rack.limit = 10*rack.POSE_COST
	join(40)
	for i in 1200:
		frame()
		if i%50==0:
			age(200)
	var before := loads
	for i in 600:
		frame()
	check(missing()==0,"vượt trần: %d người vô hình"%missing())
	check(plain()>=30 and plain()<40,"vượt trần: %d người mặc đồ dựng sẵn"%plain())
	check(loads==before,"vượt trần: còn %d lượt nạp"%(loads-before))
	check(rack.bytes<=rack.limit+rack.POSE_COST,"vượt trần: giữ %d byte"%rack.bytes)
	var mine:Dictionary = skin("mine")
	check(rack.select(mine,true,0,"NormalStand")=="" and rack.pending!="","vượt trần: dáng của mình vẫn được nạp")
	for i in 5:
		frame()
	check(rack.select(mine,true,0,"NormalStand")!="","vượt trần: dáng của mình có hình")
	# Có người đi thì người đang mặc đồ dựng sẵn được mặc đồ thật.
	for id in range(1000,1020):
		game.update_player({"peer":id,"leave":true})
	age(5000)
	for i in 200:
		frame()
	check(missing()==0 and plain()<=11,"bớt người: còn %d người mặc đồ dựng sẵn"%plain())
	game.free()

class Atlas extends Loader:
	var reads := 0
	func component(_path:String) -> Dictionary:
		reads += 1
		return {"image":ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8)),"frames":{0:{5:[0,0,8,8,0,0]}}}

# Gói mà một dáng còn giữ hình thì không đọc lại, dù đã có hơn 48 gói khác được mở sau.
func packs():
	var source := Updater.new()
	source.settings = {"origin":"","app_version":1}
	source.loader = Atlas.new()
	root.add_child(source)
	var batch := {"gate":source.actors.gate,"index":{}}
	var images := []
	for i in 100:
		var item := {"sha256":str(i)}
		images.append((await source.layer_part(batch,item,{str(i):true})).image)
	for i in 100:
		var part:Dictionary = await source.layer_part(batch,{"sha256":str(i)},{str(i):true})
		check(part.image==images[i] and part.frames.has(0),"gói %d là hình khác"%i)
	check(source.loader.reads==100,"đọc %d lượt cho 100 gói đang vẽ"%source.loader.reads)
	check(batch.components.size()==48,"giữ %d gói"%batch.components.size())
	var seen := images.map(func(image): return weakref(image))
	images.clear()
	check(seen.filter(func(row): return row.get_ref()!=null).size()==48,"thôi vẽ thì chỉ còn hình của 48 gói")
	source.free()

func verify():
	crowd(40)
	turn()
	leave()
	change_map()
	game.free()
	crowd(100)
	game.free()
	overflow()
	await packs()
	print("FAILED %d"%failures if failures else "PASS crowds over 24 outfits stay loaded, respect the memory cap and give it back")
	quit(mini(failures,1))
