extends Panel

var events := []
var cards := []
var actions := HBoxContainer.new()
var close := Button.new()

func _ready():
	hide()
	size = Vector2(1100,604)
	for i in 2:
		var box := Control.new()
		box.size = Vector2(510,501)
		add_child(box)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var title := Label.new()
		title.add_theme_font_size_override("font_size",20)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var stars = preload("res://ui/item_stars.gd").new()
		var body := RichTextLabel.new()
		body.selection_enabled = false
		body.scroll_active = true
		var author := Label.new()
		var price := Label.new()
		for label in [price,author]:
			label.clip_text = true
		price.add_theme_color_override("font_color",Color("fadd6b"))
		for row in [[icon,0,0,85,85],[title,96,0,410,56],[stars,96,59,410,26],[body,0,94,510,345],
				[author,0,443,510,26],[price,0,471,510,26]]:
			box.add_child(row[0])
			row[0].position = Vector2(row[1],row[2])
			row[0].size = Vector2(row[3],row[4])
		cards.append({"box":box,"icon":icon,"title":title,"stars":stars,"body":body,"author":author,"price":price})
	close.position = Vector2(956,532)
	close.size = Vector2(118,52)
	close.text = "Đóng"
	close.pressed.connect(hide)
	add_child(close)
	actions.position = Vector2(24,532)
	actions.size = Vector2(910,52)
	add_child(actions)

func draw_card(card:Dictionary,data:Dictionary,icons:Dictionary,textures:Dictionary):
	card.title.text = data.name
	card.title.add_theme_color_override("font_color",data.color)
	card.stars.configure(data.units,data.quality,data.color,textures,true)
	card.icon.texture = null
	var item_keys := [data.icon,"Icon/EquipIcon1.unity3d/hoicham"]
	if data.get("skill",false):
		item_keys.clear()
		var tile:Array = icons.get(data.icon,[])
		if tile.size()==4 and textures.get("skill_icons"):
			var sprite := AtlasTexture.new()
			sprite.atlas = textures.skill_icons
			sprite.region = Rect2(tile[0],tile[1],tile[2],tile[3])
			card.icon.texture = sprite
	for key in item_keys:
		var box:Array = icons.get(key,[])
		if box.size()==5 and textures.has("items%d"%int(box[0])):
			var region := AtlasTexture.new()
			region.atlas = textures["items%d"%int(box[0])]
			region.region = Rect2(box[1],box[2],box[3],box[4])
			card.icon.texture = region
			break
	card.author.text = data.author
	card.price.text = data.price
	var content:RichTextLabel = card.body
	content.clear()
	for row in data.lines:
		content.push_color(Color(row[1]))
		content.add_text(row[0]+"\n")
		content.pop()
	content.scroll_to_line(0)

func display(data:Dictionary,icons:Dictionary,textures:Dictionary):
	if data.is_empty():
		return
	cards[0].box.position = Vector2(24 if data.other else 295,18)
	cards[1].box.position = Vector2(564,18)
	cards[1].box.visible = not data.other.is_empty()
	draw_card(cards[0],data.main,icons,textures)
	if data.other:
		draw_card(cards[1],data.other,icons,textures)
	for child in actions.get_children():
		child.free()
	for item in data.actions:
		var button := Button.new()
		button.custom_minimum_size = Vector2(110,52)
		button.text = item.label
		button.pressed.connect(choose.bind(item.intent))
		actions.add_child(button)
	show()

func choose(intent:Dictionary):
	events.append(intent)
	if intent.get("op","") not in ["enhance_item","signet_item","level_up_item"]:
		hide()
