extends SceneTree
# Bộ mẫu luôn chạy. Có gói thật thì quét cả bảng món qua đúng đường nạp của game:
#   -- <world.zip> [bảng.tsv]   (actors.zip nằm cạnh; mặc định out/http/v2/world.zip)
const Art = preload("res://src/infra/content/item_art.gd")
const Loader = preload("res://src/infra/content/asset_loader.gd")
const Loot = preload("res://src/game/loot.gd")
const E1 := "Icon/EquipIcon1.unity3d"
const E2 := "Icon/EquipIcon2.unity3d"
const GROUND := "Resources/Item/MapSprite.unity3d/MapSprite"
var failed := 0

func _initialize():
	run()

func check(ok:bool,text:String):
	if not ok:
		failed += 1
		push_error(text)
		print("FAIL ",text)

static func row(id:int,sprite:String,type:=4,more:={}) -> Dictionary:
	var item := {"ItemID":id,"Name":"Món %d"%id,"IconBundleDir":E1,"Icon":sprite,"Genre":4,"DetailType":type,"Level":10,
		"SuiteID":0,"Series":1,"ItemValue":100,"IsEquip":true,"ListReqProp":[]}
	item.merge(more,true)
	return item

func samples():
	var man := {"ListReqProp":[{"ReqPropType":8,"ReqPropValue":0}]}
	var woman := {"ListReqProp":[{"ReqPropType":8,"ReqPropValue":1}]}
	var icons := {}
	for key in [E1+"/ring_a",E1+"/ring_b",E1+"/Fifa_zuqiu_s",E1+"/pendant_m",E2+"/pendant_f",E1+"/helm",E2+"/helm_x",GROUND+"/helm_x_s",
		GROUND+"/belt_y_s",E1+"/necklace_n_112",E2+"/baofu",E1+"/quest_0013_s",E1+"/hoicham",E2+"/quest_9"]:
		icons[key] = [1,0,0,64,64]
	var items := {}
	for item in [row(1,"ring_a",4,{"Level":1}),row(2,"ring_b",4),row(3,"ring_mat",4),
		row(4,"pendant_m",11,man),row(5,"pendant_f",11,woman.merged({"IconBundleDir":E2})),row(6,"pendant_Fifa_zuqiu_s",11,man),row(7,"pendant_mat",11,woman),
		row(8,"helm_x_s",9),row(9,"belt_y",8),row(10,"n_112_s",1,{"IsEquip":false}),row(11,"quest_0104_s",1,{"IsEquip":false}),
		row(12,"la_hoac",1,{"IsEquip":false}),row(13,"",1,{"IsEquip":false}),row(14,"quest_9",1,{"IsEquip":false})]:
		items[str(item.ItemID)] = item
	var before := items.duplicate(true)
	var chosen := Art.choose(items,icons)
	check(items==before,"chọn hình không được sửa bảng món")
	var expected := {
		"3":[E1+"/ring_b",false,"món 2"], # nhẫn cùng cấp thắng nhẫn khác cấp
		"6":[E1+"/pendant_m",false,"món 4"], # ngọc bội không mượn hình quả bóng chỉ vì trùng tên
		"7":[E2+"/pendant_f",false,"món 5"], # đồ nữ mượn đồ nữ
		"8":[E2+"/helm_x",true,"tên"], # cỡ lớn ở file kia thắng cỡ nhỏ
		"9":[GROUND+"/belt_y_s",true,"tên"],
		"10":[E1+"/necklace_n_112",true,"bảng"],
		"11":[E1+"/quest_0013_s",false,"bảng"],
		"12":[E2+"/baofu",false,"mặc định"],"13":[E2+"/baofu",false,"mặc định"],"14":[E2+"/quest_9",true,"tên"]}
	check(chosen.size()==expected.size(),"chỉ đụng tới món thiếu hình")
	for id in expected:
		check([chosen[id].key,chosen[id].real,chosen[id].by]==expected[id],"món %s chọn %s"%[id,chosen[id]])
	icons[E1+"/ring_mat"] = [1,0,0,64,64]
	check(not Art.choose(items,icons).has("3"),"gói có hình thật thì thôi dùng hình tạm")
	Art.apply(items,icons)
	check(items["7"].IconBundleDir==E2 and items["7"].Icon=="pendant_f","bảng món phải trỏ sang hình đã chọn")
	Art.apply(items,{}) # Gói mẫu không có hình nào thì giữ nguyên.
	check(items["7"].Icon=="pendant_f","không có hình để mượn thì giữ nguyên")

func pack(world:String,report:String):
	var actors := world.get_base_dir()+"/actors.zip"
	var loader = Loader.new()
	var data:Dictionary = await loader.load_set(world,actors,{"percent":0})
	if data.is_empty():
		check(false,"không nạp được "+world)
		return
	var zip := ZIPReader.new()
	zip.open(world)
	var raw:Dictionary = JSON.parse_string(zip.read_file("items.json").get_string_from_utf8())
	var bare := 0
	var question := 0
	var fallen := 0
	var loot = Loot.new()
	for id in data.items:
		var item:Dictionary = data.items[id]
		var key:String = item.IconBundleDir+"/"+item.Icon
		if not data.icons.has(key) or item.Icon=="hoicham":
			question += 1
		if not data.icons.has(raw[id].IconBundleDir+"/"+raw[id].Icon):
			bare += 1
		var body:Dictionary = loot.create_body(item,data.icons,{},null,0)
		if not body.icon or body.icon==data.icons[Loot.DEFAULT_ART]:
			fallen += 1
	check(question==0,"%d món còn hiện dấu hỏi"%question)
	check(fallen==0,"%d món rơi ra đất còn hiện dấu hỏi"%fallen)
	var clock := Time.get_ticks_usec()
	var chosen := Art.choose(raw,data.icons)
	clock = Time.get_ticks_usec()-clock
	check(chosen.size()==bare,"số món thay hình %d khác số món thiếu %d"%[chosen.size(),bare])
	var lines := PackedStringArray(["Mã\tTên\tHình trong cấu hình\tLoại\tHình đang dùng\tNguồn"])
	var real := 0
	var ids := chosen.keys()
	ids.sort_custom(func(a,b): return int(a)<int(b))
	for id in ids:
		var pick:Dictionary = chosen[id]
		real += int(pick.real)
		var from:String = pick.by
		if from.begins_with("món "):
			from += " "+raw[from.trim_prefix("món ")].Name.strip_edges()
		check(data.items[id].IconBundleDir+"/"+data.items[id].Icon==pick.key,"món %s lệch hình"%id)
		check(pick.by!="mặc định" or raw[id].Name=="","món %s (%s) chưa có trong bảng"%[id,raw[id].Name])
		lines.append("\t".join([id,raw[id].Name.strip_edges(),raw[id].Icon,"thật" if pick.real else "tạm",pick.key,from]))
	for id in ["8771","8760","8780","8755"]:
		if chosen.has(id) and chosen[id].by.begins_with("món "):
			check(raw[chosen[id].by.trim_prefix("món ")].DetailType==raw[id].DetailType,"món %s mượn sai loại"%id)
	for group in ["real","real_items","borrowed","borrowed_items"]:
		for name in Art.table[group]:
			check(Art.find(Art.table[group][name],data.icons)!="","item_art.json: không có hình "+Art.table[group][name])
	print("Quét %d món: %d thiếu hình, %d hình thật, %d hình tạm, %.1f ms"%[raw.size(),bare,real,bare-real,clock/1000.0])
	if report:
		var file := FileAccess.open(report,FileAccess.WRITE)
		file.store_string("\n".join(lines)+"\n")

func run():
	samples()
	var args := OS.get_cmdline_user_args()
	var world:String = args[0] if args else ProjectSettings.globalize_path("res://").path_join("../out/http/v2/world.zip")
	if FileAccess.file_exists(world):
		await pack(world,args[1] if args.size()>1 else "")
	else:
		print("SKIP quét cả bảng món: không có ",world)
	if failed==0:
		print("PASS item art")
	quit(mini(failed,1))
