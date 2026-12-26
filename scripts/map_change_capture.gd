extends "role_panel_capture.gd"
# Đổi bản đồ trong chính client với gói hình thật rồi soi 1,5 giây đầu sau khi màn chờ tắt (KiemTheMobile#282): khung nào
# hiện thân dựng sẵn thay cho đồ đang mặc, khung nào chưa có tên. Chạy như role_panel_capture.gd, thêm:
#   --map=<bản đồ tới> --at=<x,y> --turn=<hướng 0–7> --shots=<số ảnh, cách nhau 0,1 giây>
#   --slow=<ms>: giao hình trang phục muộn chừng đó, như máy đọc và giải mã chậm.
const WATCH_MS := 1500

class SlowWardrobe extends "res://src/game/wardrobe.gd":
	var delay := 0.0
	func complete(job:Dictionary,data:Dictionary):
		await Engine.get_main_loop().create_timer(delay).timeout
		super(job,data)

func run():
	if not await enter():
		return
	var game = client.game.world.field
	var slow := SlowWardrobe.new()
	slow.delay = float(option("slow"))/1000.0
	game.wardrobe = slow
	if not await until(func(): return not game.state.outfit.is_empty(),"hình trang phục"):
		return
	await step(60)
	print("SUIT ",game.suit," bundled=",game.bundled_suit()," worn=",not game.state.outfit.is_empty())
	assert(not game.bundled_suit() and game.state.outfit)
	await look("dang-nhap",0)
	var place := option("at").split(",")
	var map := int(option("map"))
	var change := {1:ROLE,2:1,3:map,4:int(place[0]),5:int(place[1]),6:int(option("turn")),7:-1}
	assert(peer.put_packet(record(0,frame(123,Proto.encode("scmap_change",change))))==OK)
	if not await until(func(): return ui.cover.visible,"màn chờ"):
		return
	var covered := Time.get_ticks_msec()
	if not await until(func(): return client.phase=="playing" and game.map_id==map and not ui.cover.visible,"sang bản đồ"):
		return
	print("COVER ms=",Time.get_ticks_msec()-covered)
	await look("sang-%d"%map,int(option("shots")))
	quit()

# Gọi ngay ở khung mở màn: khung đầu tiên được đếm chính là khung đó.
func look(name:String,shots:int):
	var game = client.game.world.field
	var start := Time.get_ticks_msec()
	var total := 0
	var bare := 0
	var nameless := 0
	var last_bare := -1
	var last_nameless := -1
	var pictures := []
	while Time.get_ticks_msec()-start<WATCH_MS:
		var at := Time.get_ticks_msec()-start
		total += 1
		if game.state.outfit.is_empty():
			bare += 1
			last_bare = at
		if not ui.role_headers.rows.any(func(row): return row.leader and row.name and row.hp>=0):
			nameless += 1
			last_nameless = at
		if pictures.size()<shots and at>=pictures.size()*100:
			pictures.append([at,root.get_texture().get_image()])
		await step()
	for i in pictures.size():
		pictures[i][1].save_png(out.path_join("%s-%s-%02d-%dms.png"%[title,name,i,pictures[i][0]]))
	print("LOOK %s frames=%d bundled_body=%d last_ms=%d no_name=%d last_ms=%d"%[name,total,bare,last_bare,nameless,last_nameless])
