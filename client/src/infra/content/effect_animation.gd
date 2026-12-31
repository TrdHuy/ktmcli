extends RefCounted

const Region = preload("region.gd")

static func item(row:Dictionary,phase:String,direction:int) -> Dictionary:
	if phase not in ["Fly","FadeOut","Explode"] or direction<0 or direction>=16:
		return {}
	var options = row.get(phase)
	if not options is Array or options.size() not in [1,16]:
		return {}
	if phase=="Explode" and options.size()!=1:
		return {}
	var entry = options[0 if options.size()==1 else direction]
	return entry if Region.item(entry) else {}

static func companion(phase:String) -> String:
	match phase:
		"Fly": return "FadeOut"
		"FadeOut": return "Fly"
	return ""

static func aura(row) -> bool:
	return row is Dictionary and row.get("Loop") is bool and row.get("PosType") is String and Region.item(row.get("item"))

static func cue(index:Dictionary,id:int,phase:String) -> String:
	if not index.get("actors") is Dictionary or not index.get("clips") is Dictionary:
		return ""
	var phases = index.actors.get(str(id))
	if not phases is Dictionary or not phases.get(phase) is String:
		return ""
	var name:String = phases[phase]
	return name if not name.is_empty() and Region.item(index.clips.get(name)) else ""

# A nondirectional sprite can be used with several directions or several
# effects. The scene owns its texture; the lookup table must not retain it.
var sheets := {}

func lookup(digest:String) -> Dictionary:
	if not sheets.has(digest):
		return {}
	var sheet = sheets[digest].get_ref()
	return sheet.clip() if sheet else {}

func remember(digest:String,data:Dictionary,path:="") -> Dictionary:
	if not data:
		return {}
	var sheet := Sheet.new()
	sheet.image = data.image
	sheet.frames = data.frames
	sheet.path = path
	sheets[digest] = weakref(sheet)
	return sheet.clip()

class Sheet:
	var image
	var frames:Array
	var path:String                                          # gói đã tải của hình này

	func clip() -> Dictionary:
		return {"sheet":self,"image":image,"frames":frames}
