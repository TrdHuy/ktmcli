extends SceneTree

# Sang bản đồ mới, nhân vật phải mặc đúng áo và cầm đúng vũ khí từ khung đầu tiên sau màn chờ (KiemTheMobile#282).
# Thân dựng sẵn trong gói luôn mặc áo xanh cầm kiếm, chỉ được hiện khi nhân vật thật sự mặc như vậy, hoặc khi hình của
# bộ đồ không tải được.
const Field = preload("res://src/game/field.gd")
const Gate = preload("res://src/game/entry_gate.gd")
const ME := 200108
const SABER := 10100
const ARMOR := 3154
const TRIAL := {"actors":0,"window":[]}
const FRAME_MS := 16
const LOAD_FRAMES := 30
var sheet := ImageTexture.create_from_image(Image.create(8,8,false,Image.FORMAT_RGBA8))
var gate := Gate.new()
var game
var now := 0
var asked := []
var failures := 0

func _initialize():
	verify.call_deferred()

func check(good:bool,what:String):
	if not good:
		failures += 1
		print("SCRIPT ERROR ",what)

func body(key:String) -> Dictionary:
	var box := [0,0,8,8,0,0]
	return {"count":1,"period":100,"poses":range(8).map(func(_i): return [box]),"key":key}

func dress(armor:int,weapon:int) -> Array:
	var rows := []
	for gear in [[501,weapon,3],[502,armor,1]]:
		if gear[1]:
			rows.append({1:gear[0],2:gear[1],3:gear[2],4:0,7:0,9:1,10:0,11:-1,13:0})
	return rows

func build():
	game = Field.new()
	root.add_child(game)
	game.visuals = {"parts":{"MaleWeapon":{"0":"kongshou","1":"danshoujian01","2":"dandao07"},"MaleArmor":{"0":"armor00","7":"armor07"},"MaleHead":{"0":"helm00"}}}
	game.tables = {"maps":{},"rules":{}}
	game.items = {str(SABER):{"Category":13,"ResMale":2},str(ARMOR):{"Category":2,"ResMale":7},"10030":{"Category":12,"ResMale":1}}
	for key in ["MeleeWNormalStand","FreeNormalStand","MeleeWRun","FreeRun"]:
		game.clips[key] = body(key)
		game.stage.sprites.clips[key] = game.clips[key]
		game.stage.sprites.textures[key] = sheet

func change(phase:String,goods:=[],direction:=0):
	game.session({"phase":phase,"local_id":ME,"spawn":Vector2(400,400),"direction":direction,"name":"QA","goods":goods,"vitals":{"sex":0}})
	if phase=="playing":
		game.alive = true
		gate.begin(now)
	else:
		gate.cancel()

# Hình đã giải mã của một tư thế, như infra trả về.
func art(request:Dictionary) -> Dictionary:
	return {"action":"dandao_stand","order":{"DEFAULT":{"Dirs":{str(request.direction):[5.0]}}},
		"parts":{"Armor":{"image":sheet,"frames":{0:{5:[0,0,8,8,0,0]}}}}}

# Chạy một khung. Mỗi tư thế tới sau LOAD_FRAMES khung; good=false là gói không có hình. true khi màn chờ còn che.
func frame(good:=true) -> bool:
	now += FRAME_MS
	var due := asked.filter(func(row): return row[1]<=now)
	asked = asked.filter(func(row): return row[1]>now)
	for row in due:
		game.wardrobe.complete(row[0],art(row[0]) if good else {})
	game.advance(FRAME_MS/1000.0,TRIAL,0.0)
	var request:Dictionary = game.wardrobe.take()
	if request:
		asked.append([request,now+LOAD_FRAMES*FRAME_MS])
	game.stage.render(game.state)
	if gate.started>=0:
		game.entry_ready(gate,now,{})
	return gate.started>=0

# Chạy tới khi mở màn. Trả số khung còn che; -1 là không bao giờ mở.
func reveal(good:=true) -> int:
	for i in 400:
		if not frame(good):
			return i+1
	return -1

func worn() -> bool:
	return not game.state.outfit.is_empty()

# Sau khi mở màn, không khung nào được thấy thân dựng sẵn.
func stays(what:String):
	var wrong := 0
	for i in 60:
		wrong += int(not worn())
		frame()
	check(wrong==0,"%s: %d/60 khung đầu hiện thân dựng sẵn"%[what,wrong])

func verify():
	build()
	var goods := dress(ARMOR,SABER)
	change("playing",goods,2)
	check(game.suit.Armor=="armor07" and game.suit.Weapon=="dandao07","đồ đang mặc")
	check(reveal()>0,"đăng nhập thì mở màn")
	stays("vào bản đồ đầu tiên, chưa có hình nào")

	# Cùng hướng: hình đang mặc còn dùng được, không phải chờ thêm.
	change("loading_region")
	for i in 5:
		frame()
	change("playing",goods,2)
	var waited := reveal()
	check(waited*FRAME_MS<=Gate.INITIAL_MS+FRAME_MS,"sang bản đồ, hình đã có mà màn chờ kéo dài %d ms"%(waited*FRAME_MS))
	stays("sang bản đồ, giữ hướng cũ")

	# Hướng mới chưa có hình: màn chờ mở ngay khi hình tới.
	change("loading_region")
	change("playing",goods,5)
	waited = reveal()
	check(waited>0 and waited<=LOAD_FRAMES+2,"chờ %d khung cho hình tới sau %d khung"%[waited,LOAD_FRAMES])
	stays("sang bản đồ, quay hướng khác")

	# Yêu cầu của bản đồ cũ còn dở không được chặn bản đồ mới.
	game.pad.octant = 7
	game.motion.facing = 7
	frame()
	check(game.wardrobe.pending!="","đang tải hướng 7")
	change("loading_region")
	change("playing",goods,7)
	check(reveal()>0,"mở màn khi hình cũ tải dở")
	stays("sang bản đồ lúc hình đang tải dở")

	# Không có hình thì vẫn phải vào được bản đồ.
	change("loading_region")
	change("playing",goods,1)
	check(reveal(false)>0,"hình hỏng thì vẫn mở màn")
	check(not worn(),"hình hỏng thì dùng thân dựng sẵn")

	# Người đang mặc đúng bộ dựng sẵn thì không chờ hình nào.
	change("loading_region")
	change("playing",dress(0,10030),1)
	check(game.bundled_suit(),"bộ dựng sẵn")
	waited = reveal()
	check(waited*FRAME_MS<=Gate.INITIAL_MS+FRAME_MS,"bộ dựng sẵn mở màn sau %d ms"%(waited*FRAME_MS))

	# Rời nhân vật thì bỏ hình.
	change("roster")
	check(game.wardrobe.cache.is_empty(),"về màn chọn nhân vật thì trả hình")
	game.free()
	headers()
	print("FAILED %d"%failures if failures else "PASS outfit, name and life bar are right on the first frame after a map change")
	quit(mini(failures,1))

# Tên và thanh máu của nhân vật chính có ngay khi mở màn; hồi sinh giữa cảnh vẫn chờ như Unity.
func headers():
	var panel = load("res://src/ui/role_headers.gd").new()
	root.add_child(panel)
	var row := {"id":ME,"serial":1,"leader":true,"mounted":false,"name":"QA","hp":50,"mp":50,"mantle":{},"office":{}}
	panel.update_rows([row],{},1,0,true)
	check(panel.rows.size()==1,"tên và thanh máu sẵn sàng trong lúc còn màn chờ")
	panel.update_rows([row],{},1,400,false)
	check(panel.rows.size()==1,"tên và thanh máu có ở khung mở màn")
	row.serial = 2
	panel.update_rows([row],{},1,416,false)
	check(panel.rows.is_empty(),"nhân vật dựng lại giữa cảnh thì chờ như Unity")
	panel.free()
