extends RefCounted

# Khung 2230x1080, tính từ góc trên trái của vùng an toàn.
const FACE := Rect2(67,38,190,190)
const SMALL := Rect2(64,32,114,114)                          # chân dung lúc thu gọn (KiemTheMobile#429)
const FILLS := ["Background_HP","Background_MP","Background_Physical"]
const COLORS := [Color("a43b31"),Color("3076ad"),Color("457f59")]

const LOW := 0.25                                            # còn dưới phần này của máu tối đa thì báo máu thấp

static func low(data:Dictionary) -> bool:
	return data.has("limits") and data.values[0]>0 and data.values[0]<data.limits[0]*LOW

static func element_icon(faction:int,schools:Dictionary,elements:Dictionary) -> String:
	var school:Dictionary = schools.get(str(faction),{})
	if school.get("ID",0)==0:
		return ""
	var element:Dictionary = elements.get(int(school.Elemental),{})
	return element.icons[1] if element else ""

var level := 1
var labels := ["","",""]
var numbers := ["","",""]                                    # như labels, viết cho HUD
var bars := [1.0,1.0,0.0,0.0]
var limits := [0,0,0]
var connected := false

# 23609 -> 23.609
static func grouped(value:int) -> String:
	var text := str(absi(value))
	for i in range(text.length()-3,0,-3):
		text = text.insert(i,".")
	return text if value>=0 else "-"+text

func refresh(data:Dictionary):
	if data.is_empty():
		if connected:
			level = 1
			bars = [1.0,1.0,0.0,0.0]
			labels = ["","",""]
			connected = false
		return
	if not connected:
		bars.fill(0.0)
	connected = true
	level = data.level
	for i in 4:
		var limit:int = data.limits[i]
		if limit==0:
			continue
		var current:int = data.values[i]
		bars[i] = clampf(float(current)/limit,0,1)
		if i<3:
			var next := "%d/%d"%[current,limit]
			limits[i] = limit
			if labels[i]!=next:
				labels[i] = next
				numbers[i] = grouped(current)+" / "+grouped(limit)

# Số viết trong lúc thanh đang chạy tới mức mới.
func number(i:int,share:float) -> String:
	return grouped(roundi(share*limits[i]))+" / "+grouped(limits[i])
