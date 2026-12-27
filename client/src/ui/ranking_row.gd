extends HBoxContainer

const Spans = preload("name_spans.gd")
const COLORS := {1:Color("ffff1a"),2:Color("00ff00"),3:Color("8abdff"),4:Color("ffac47"),5:Color("c8bcbc")}
const HEADERS := ["Hạng","Tên nhân vật","Cấp độ","Môn phái","Giá trị"]
const MEDALS := ["hoat-dong/hang_1","hoat-dong/hang_2","hoat-dong/hang_3"]
var fields := []

func _init():
	add_theme_constant_override("separation",3)
	for width in [56,188,74,143,146]:
		var label := Label.new()
		label.custom_minimum_size = Vector2(width,30)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.clip_text = true
		add_child(label)
		fields.append(label)

func dress(kit):
	for field in fields:
		kit.write(field,kit.TEXT,kit.Fit.points(kit.font(kit.TEXT),field.text,field.custom_minimum_size,21,12,false),kit.tone(field.get_theme_color("font_color"),kit.GOLD))

# Nền của một dòng trong bảng, ba hạng đầu có huy chương.
func decorate(kit,rank:int):
	kit.lining(self,"chung/dong_ds",0.22,1)
	if rank>=1 and rank<=MEDALS.size():
		var beside := StyleBoxEmpty.new()
		beside.content_margin_left = 34
		fields[0].add_theme_stylebox_override("normal",beside)
		fields[0].add_child(kit.picture(MEDALS[rank-1],Rect2(0,2,24,26)))

func header():
	for i in fields.size():
		fields[i].text = HEADERS[i]
		fields[i].add_theme_color_override("font_color",Color("f7d68b"))

# Server đánh hạng từ 0 (RankingManager.cs), người chơi đọc từ 1.
static func place(row:Dictionary) -> int:
	return row.get(8,0)+1

func display(row:Dictionary,factions:Dictionary):
	var school:Dictionary = factions.get(str(row.get(4,0)),{})
	var values := [place(row),Spans.plain(row.get(3)),row.get(6,0),school.get("Name",""),row.get(7,0)]
	for i in fields.size():
		fields[i].text = str(values[i]) if row and values[i]!=null else ""
	fields[3].add_theme_color_override("font_color",COLORS.get(int(school.get("Elemental",0)),Color.WHITE))
