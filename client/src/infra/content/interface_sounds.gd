extends RefCounted
# Gói âm giao diện (KiemTheMobile#416), nhóm "am" của bộ hình: am.json và các tệp WAV.
const Pcm = preload("pcm.gd")
const Layouts = preload("panel_layouts.gd")
const TABLE := "am.json"
const SCHEMA := "kiemthe.ui.am.v1"

# rows: tệp trong gói. Trả clips (tên tệp -> AudioStreamWAV) và rules (khóa "am" của am.json). Âm sai dạng, thiếu hay hỏng một tệp thì
# bỏ riêng âm đó. am.json hỏng thì cả hai rỗng.
static func read(rows:Dictionary) -> Dictionary:
	var result := {"clips":{},"rules":{}}
	var table = JSON.parse_string(rows[TABLE].pack.bytes(TABLE).get_string_from_utf8()) if rows.has(TABLE) else null
	if not table is Dictionary or table.get("schema")!=SCHEMA or not table.get("am") is Dictionary:
		push_warning("INTERFACE_SOUNDS invalid table")
		return result
	for name in table.am:
		var clips := takes(rows,table.am[name])
		if clips:
			result.rules[name] = table.am[name]
			result.clips.merge(clips)
		else:
			push_warning("INTERFACE_SOUNDS invalid sound ",name)
	return result

static func takes(rows:Dictionary,rule) -> Dictionary:
	if not rule is Dictionary or not rule.get("tep") is Array \
			or not Layouts.numbers([rule.get("gain_db"),rule.get("toi_da"),rule.get("cach_ms"),rule.get("lech_cao_do")],4):
		return {}
	var clips := {}
	for file in rule.tep:
		var clip:AudioStreamWAV = Pcm.stream(rows[file].data) if rows.get(file,{}).has("data") else null
		if clip==null:
			return {}
		clips[file] = clip
	return clips
