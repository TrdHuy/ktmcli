extends Node2D
# Mục B3: đứng → ném → đứng, đổi hướng giữa clip, theo thời gian thật và bộ đếm frame của production.
# S, T, Tx đứng thành ba hàng, tám cột là tám hướng bắt đầu, vẽ bằng sprites.gd trong cùng một khung.
# --out=<thư mục>: ghi mỗi lần đổi frame một ảnh và timeline.json (giây, việc, hướng, frame của từng cột).
const Pack = preload("pack.gd")
const Sprites = preload("res://src/game/stage/sprites.gd")
const Cycle = preload("res://src/game/character_cycle.gd")
const KINDS := ["S","T","Tx"]
const IDLE := 1.0      # field.gd: đứng yên một vòng 1 giây
const THROW := 0.96    # 8 frame x 120 ms của clip gốc
# [giây bắt đầu, việc, cộng hướng]. Hướng đổi giữa vòng đứng (2.75) và giữa cú ném (3.98).
const PLAN := [[0.0,"idle",0],[1.35,"throw",0],[2.31,"idle",0],[2.75,"idle",1],[3.5,"throw",1],[3.98,"throw",2],[4.46,"idle",2],[5.7,"end",2]]
var packs := []
var cycles := []
var stage:Node2D
var clock := -1.0
var step := 0
var rows := []
var shots := []
var shown := []
var out := ""

func _ready():
	RenderingServer.set_default_clear_color(Color8(74,79,92))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	for k in KINDS:
		var pack = Pack.new()
		pack.load_variant(k)
		packs.append(pack)
	for i in 8:
		cycles.append(Cycle.new())
	stage = Sprites.new()
	add_child(stage)
	get_window().size = Vector2i(1280,720)
	await get_tree().create_timer(0.5).timeout
	clock = 0.0

func _process(delta:float):
	if clock<0:
		return
	if rows:
		clock += delta
	while step+1<PLAN.size() and clock>=PLAN[step+1][0]:
		step += 1
	var now:Array = PLAN[step]
	if now[1]=="end":
		clock = -1
		finish()
		return
	var pose := []
	for i in 8:
		var facing:int = (i+now[2])%8
		var slot := 0
		if now[1]=="throw":     # như field.gd khi striking: frame theo phần đã đi của cú đánh
			var begin := clock
			for p in PLAN:
				if p[1]=="throw" and p[0]<=clock and (p[0]==PLAN[step][0] or PLAN[PLAN.find(p)+1][0]==PLAN[step][0]):
					begin = p[0]
					break
			slot = floori((clock-begin)/THROW*8)%8
			cycles[i].interrupt(slot)
			slot += 10
		else:
			slot = cycles[i].sample(delta,"idle",facing,10,IDLE,false)
		pose.append([facing,slot])
	rows.append([snappedf(clock,0.0001),now[1],pose[0][0],pose[0][1]])
	if pose!=shown:
		shown = pose
		draw(pose)

func draw(pose:Array):
	var players := []
	for v in 3:
		for i in 8:
			players.append({"id":v*8+i+1,"pos":Vector2(80+i*140,160+v*180),"title":"","lift":0.0,"parts":packs[v].parts[pose[i][0]][pose[i][1]]})
	stage.render({"players":players,"display":[0,0,0,0,0,1,0,0,0,0,0,0,0,1],"trial":{"actors":0},"focus":Vector2.ZERO,"origin":Vector2.ZERO,"area":Rect2(),"elapsed":clock,"title":"","outfit":[],"role_headers":true,"action":""})
	var entry := [rows.back(),null]
	shots.append(entry)
	await RenderingServer.frame_post_draw
	entry[1] = get_viewport().get_texture().get_image().get_region(Rect2i(0,20,1130,540))

func finish():
	await get_tree().process_frame
	for i in shots.size():
		shots[i][1].save_png("%s/%03d.png"%[out,i])
	FileAccess.open(out+"/timeline.json",FileAccess.WRITE).store_string(JSON.stringify({"plan":PLAN,"shots":shots.map(func(s): return s[0]),"updates":rows}))
	print("KTMBENCH sequence ",shots.size()," ảnh, ",rows.size()," lần cập nhật")
	get_tree().quit()
