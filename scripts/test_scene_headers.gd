extends SceneTree

const Item = preload("res://ui/hud/item_headers.gd")
const Monster = preload("res://ui/monster_headers.gd")
const Role = preload("res://ui/role_headers.gd")

func _initialize():
	verify.call_deferred()

func verify():
	root.size = Vector2i(1280,720)
	var item := Item.new()
	var mob := Monster.new()
	var role := Role.new()
	for node in [item,mob,role]:
		root.add_child(node)
	# Draw the empty overlay once before the first drop sets the font size.
	await process_frame
	await process_frame
	var drops := [{"header":Vector2(200,140),"title":"Stone","color":Color.YELLOW}]
	assert(item.refresh(drops) and item.points==14)
	assert(not item.refresh(drops))
	drops[0].header += Vector2(0.4,0)
	assert(not item.refresh(drops))
	drops[0].color = Color.WHITE
	assert(item.refresh(drops) and item.rows[0].color==Color.WHITE)
	drops[0].title = ""
	assert(item.refresh(drops) and not item.rows)
	assert(not item.refresh([]))
	drops[0].title = "Tea"
	assert(item.refresh(drops) and item.rows[0].name=="Tea")
	var art := ImageTexture.create_from_image(Image.create(13,13,false,Image.FORMAT_RGBA8))
	var images := {"Background_TheLuc":art,"Scene_HPThumb":art,"Scene_MPThumb":art,
		"Background_Chat":art,"Icon_Doitruong":art,"PK 1":art}
	var state := {"trial":{"actors":0},"focus":Vector2(200,200),"zoom":1.0,"display":[0,0,0,0,0,0,0,1]}
	var entry := {"actor":[7,1,true],"pos":Vector2(200,300),"phase":0.0,"key":"idle","portal":false,"hostile":true,"title":"Monster"}
	var monsters := {7:{3:"Class",4:2,9:37,10:100,17:0}}
	mob.update_rows(state,[entry],{},monsters,{},{},images,1,0)
	assert(mob.update_rows(state,[entry],{},monsters,{},{},images,1,100))
	assert(mob.track==art and mob.hp==art and mob.rows[0].percent==37)
	var row := {"id":2,"leader":false,"mounted":false,"point":Vector2(400,330),"bubble":Vector2(400,280),
		"name":"Friend","color":Color.WHITE,"hp":75,"hp_color":Color.GREEN,"mp":35,"team":"Icon_Doitruong",
		"pk":"PK 1","title":"Title","guild":"Guild","personal":"Rank","mantle":{},"office":{}}
	role.update_rows([row],images,1,0)
	assert(role.update_rows([row],images,1,200))
	for i in 200:
		assert(not role.update_rows([row],images,1,201+i))
		assert(not mob.update_rows(state,[entry],{},monsters,{},{},images,1,201+i))
		assert(not item.refresh(drops))
	row.hp = 70
	assert(role.update_rows([row],images,1,500))
	assert(not role.update_rows([row],images,1,501))
	monsters[7][9] = 30
	assert(mob.update_rows(state,[entry],{},monsters,{},{},images,1,501))
	assert(mob.update_rows(state,[],{},monsters,{},{},images,1,501))
	assert(not mob.active and not mob.rows)
	role.show_chat(2,"Message ".repeat(15),600)
	role.update_rows([row],images,1,1099)
	assert(not role.bubbles[2].ready)
	assert(role.update_rows([row],images,1,1100))
	var bubble:Dictionary = role.bubbles[2]
	var frame := role.chat_layout(bubble,1.0)
	assert(frame.size.x==350 and frame.end.y==row.bubble.y and bubble.paragraph.get_line_count()>1)
	var paragraph = bubble.paragraph
	assert(role.chat_layout(bubble,1.0)==frame and is_same(paragraph,bubble.paragraph))
	await process_frame
	row.bubble += Vector2(20,0)
	role.update_rows([row],images,1,1199)
	assert(bubble.point.x==400)
	role.update_rows([row],images,1,1200)
	assert(bubble.point.x==420)
	role.show_chat(2,"Short",2000,0)
	role.update_rows([row],images,1,2500)
	assert(role.bubbles[2].alpha==0.5)
	role.update_rows([row],images,1,3000)
	assert(not role.bubbles)
	role.show_chat(2,"Old",3100)
	row.leader = true
	role.update_rows([row],images,1,3100)
	assert(not role.bubbles and not role.rows)
	role.show_chat(2,"Lead",3100)
	for i in 6:
		role.update_rows([row],images,1,4100+i*16)
		assert(role.bubbles[2].ready==(i==5))
	assert(not role.rows)
	await process_frame
	role.update_rows([],images,2,4300)
	assert(not role.bubbles and not role.active)
	assert(not role.update_rows([],images,2,4301))
	assert(mob.mouse_filter==Control.MOUSE_FILTER_IGNORE and role.mouse_filter==Control.MOUSE_FILTER_IGNORE)
	for node in [item,mob,role]:
		node.free()
	print("PASS scene headers, same-tick removal, 200 idle updates, chat timing and reuse")
	quit()
