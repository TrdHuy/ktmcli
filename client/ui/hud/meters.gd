extends RefCounted

# 1920x1080 prefab units mapped into the 1280x720 logical viewport.
const FACE := Rect2(22,30,100,100)
const FILLS := ["Background_HP","Background_MP","Background_Physical"]
const COLORS := [Color("a43b31"),Color("3076ad"),Color("457f59")]

static func element_icon(faction:int,schools:Dictionary,elements:Dictionary) -> String:
	var school:Dictionary = schools.get(str(faction),{})
	if school.get("ID",0)==0:
		return ""
	var element:Dictionary = elements.get(int(school.Elemental),{})
	return element.icons[1] if element else ""

var level := 1
var labels := ["","",""]
var bars := [1.0,1.0,0.0,0.0]
var connected := false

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
			labels[i] = "%d/%d"%[current,limit]
