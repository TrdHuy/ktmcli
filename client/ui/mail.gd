extends Control

var launch := Button.new()
var panel := Panel.new()
var rows := ItemList.new()
var message := RichTextLabel.new()
var attachments := ItemList.new()
var textures := {}
var claim := Button.new()
var remove := Button.new()
var selected := 0
var events := []

func button(node:Button,caption:String,point:Vector2,action:String):
	panel.add_child(node)
	node.position = point
	node.size = Vector2(150,50)
	node.text = caption
	node.pressed.connect(func(): events.append({"op":"mail","action":action,"id":selected}))

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	add_child(launch)
	launch.position = Vector2(1060,180)
	launch.size = Vector2(126,45)
	launch.text = "Thư"
	launch.pressed.connect(func(): events.append({"op":"mail","action":"list"}))
	add_child(panel)
	panel.hide()
	panel.size = Vector2(800,480)
	var close := Button.new()
	panel.add_child(close)
	close.position = Vector2(654,12)
	close.size = Vector2(126,45)
	close.text = "Đóng"
	close.pressed.connect(panel.hide)
	var heading := Label.new()
	panel.add_child(heading)
	heading.position = Vector2(24,20)
	heading.text = "Hộp thư"
	panel.add_child(rows)
	rows.position = Vector2(20,70)
	rows.size = Vector2(280,385)
	rows.item_selected.connect(func(index): events.append({"op":"mail","action":"read","id":rows.get_item_metadata(index)}))
	panel.add_child(message)
	message.position = Vector2(320,70)
	message.size = Vector2(460,326)
	panel.add_child(attachments)
	attachments.position = Vector2(320,282)
	attachments.size = Vector2(460,110)
	attachments.fixed_icon_size = Vector2i(44,44)
	attachments.hide()
	button(claim,"Nhận tất cả",Vector2(320,408),"claim")
	button(remove,"Xóa thư",Vector2(630,408),"delete")

func layout(view:Vector2):
	size = view
	panel.position = (view-panel.size)/2

func receive(state:Dictionary):
	if state.open:
		panel.show()
	selected = state.selected
	rows.clear()
	message.clear()
	attachments.clear()
	attachments.visible = not state.get("attachments",[]).is_empty()
	message.size.y = 202 if attachments.visible else 326
	for goods in state.get("attachments",[]):
		var image:AtlasTexture
		var box:Array = goods.icon
		if box.size()==5 and textures.has("items%d"%int(box[0])):
			image = AtlasTexture.new()
			image.atlas = textures["items%d"%int(box[0])]
			image.region = Rect2(box[1],box[2],box[3],box[4])
		var index := attachments.add_item("%s × %d"%[goods.name,goods.count],image,false)
		attachments.set_item_custom_fg_color(index,goods.color)
	claim.disabled = true
	remove.disabled = true
	for row in state.letters:
		var index := rows.add_item(("● " if row[8]==0 else "")+row[11])
		rows.set_item_metadata(index,row[1])
		if row[1]!=selected:
			continue
		rows.select(index)
		remove.disabled = false
		var content := "%s\n%s · %s\n\n%s"%[row[11],row[3],row[4],row[12]]
		if row[10]==1:
			content += "\n\n"+state.get("money","")
			claim.disabled = row[13]<=0 and row[14]<=0 and not row[15]
		message.text = content
