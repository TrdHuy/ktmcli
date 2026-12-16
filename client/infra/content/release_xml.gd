extends RefCounted

const FIELDS := {
	"CdnUrl":["Url"],
	"Application":["VerText","VerCode"],
	"Resource":["VerText","VerCode"],
	"LoadingResourceScreen":["FileName","MD5"],
	"Store":["AppsIosUrl","AppsAndroidUrl","Msg"],
	"UpdateInfo":["PushVoiceUrl","GetVoiceUrl","ServerListUrl","ServerListUrlBackUp","VerifyAccountSDK","LoginAccountSDK","RegisterAccountSDK","FileUpdateUrl"]
}
const FILE := ["ID","FileSize","Name","IsEncryption","MD5"]
const ZIP := ["ID","FileSize","Name","Flag","IsMap","IsFistDownload","MD5"]
enum Decision { PLAY, APP, SCREEN, RESOURCES, BOTH }

static func integer(s:String) -> bool:
	var v := s.strip_edges()
	return v.is_valid_int() and v.to_int()>=-2147483648 and v.to_int()<=2147483647

static func parse(buffer:PackedByteArray,config:bool) -> Dictionary:
	if buffer.is_empty() or buffer.has(0):
		return {}
	if config:
		var start := 0
		while start+3<=buffer.size() and buffer[start]==0xEF and buffer[start+1]==0xBB and buffer[start+2]==0xBF:
			start += 3
		if start==buffer.size():
			return {}
		if start:
			buffer = buffer.slice(start)
	var xml := XMLParser.new()
	if xml.open_buffer(buffer)!=OK:
		return {}
	var result := {} if config else {"File":[],"Zip":[]}
	var stack := []
	var seen := false
	while true:
		var status := xml.read()
		if status==ERR_FILE_EOF:
			break
		if status!=OK:
			return {}
		if xml.get_node_type()==XMLParser.NODE_TEXT and stack.is_empty():
			if not xml.get_node_data().strip_edges().is_empty():
				return {}
		elif xml.get_node_type()==XMLParser.NODE_ELEMENT_END:
			if stack.is_empty() or stack.pop_back()!=xml.get_node_name():
				return {}
		elif xml.get_node_type()==XMLParser.NODE_ELEMENT:
			var tag := xml.get_node_name()
			var depth := stack.size()
			if not xml.is_empty():
				stack.append(tag)
			if depth==0:
				if seen or (not config and tag!="UpdateList"):
					return {}
				seen = true
				if config:
					if not xml.has_attribute("URL"):
						return {}
					result.URL = xml.get_named_attribute_value("URL")
				continue
			if depth!=1:
				continue
			var keys:Array = []
			if config:
				if not FIELDS.has(tag) or result.has(tag):
					continue
				keys = FIELDS[tag].duplicate()
				if tag=="UpdateInfo" and xml.has_attribute("ChangePasswordSDK"):
					keys.append("ChangePasswordSDK")
			elif tag in ["File","Zip"]:
				keys = FILE if tag=="File" else ZIP
			else:
				continue
			var row := {}
			for key in keys:
				if not xml.has_attribute(key):
					return {}
				var text := xml.get_named_attribute_value(key)
				if key in ["ID","FileSize","Flag"]:
					if not integer(text):
						return {}
					row[key] = text.to_int()
				elif key in ["IsEncryption","IsMap","IsFistDownload"]:
					text = text.strip_edges().to_lower()
					if text not in ["true","false"]:
						return {}
					row[key] = text=="true"
				else:
					row[key] = text
			if config:
				result[tag] = row
			else:
				result[tag].append(row)
	if not seen or not stack.is_empty() or (config and not result.has_all(FIELDS.keys())):
		return {}
	return result

static func element(tag:String,row:Dictionary) -> String:
	var out := "<"+tag
	# NativeSha256 belongs to the transfer plan, never the saved XML.
	var keys:Array = FILE if tag=="File" else (ZIP if tag=="Zip" else row.keys())
	for key in keys:
		out += " "+key+"=\""+str(row[key]).xml_escape(true)+"\""
	return out+" />"

static func encode(doc:Dictionary) -> String:
	if doc.has("URL"):
		var text := "<Config URL=\""+str(doc.URL).xml_escape(true)+"\">"
		for tag in FIELDS:
			text += element(tag,doc[tag])
		return text+"</Config>"
	var text := "<UpdateList>"
	for tag in ["File","Zip"]:
		for row in doc[tag]:
			text += element(tag,row)
	return text+"</UpdateList>"

static func initial(doc:Dictionary) -> Dictionary:
	var size := 0
	var items := []
	for row in doc.File+doc.Zip:
		if row.get("IsFistDownload",true):
			items.append(row.duplicate())
			size += row.FileSize
	return {"bytes":size,"items":items}

static func decide(local:Dictionary,remote:Dictionary) -> int:
	if local.is_empty() or remote.is_empty():
		return -1
	if not integer(local.Application.VerCode) or not integer(remote.Application.VerCode):
		return -1
	if local.Application.VerCode.to_int()<remote.Application.VerCode.to_int():
		return Decision.APP
	if not integer(local.Resource.VerCode) or not integer(remote.Resource.VerCode):
		return -1
	var changed:bool = local.LoadingResourceScreen.MD5.to_lower()!=remote.LoadingResourceScreen.MD5.to_lower()
	return classify(local.Resource.VerCode.to_int()<remote.Resource.VerCode.to_int(),changed)

static func classify(resources:bool,changed:bool) -> int:
	if resources:
		return Decision.BOTH if changed else Decision.RESOURCES
	return Decision.SCREEN if changed else Decision.PLAY

static func description(doc:Dictionary) -> String:
	return "%s - Version %s"%[doc.Application.VerText,doc.Application.VerCode]

static func installed(builtin:Dictionary,saved:Dictionary) -> Dictionary:
	if builtin.is_empty() or not integer(builtin.Application.VerCode):
		return builtin
	if saved.is_empty() or not integer(saved.Application.VerCode):
		return builtin
	return builtin if builtin.Application.VerCode.to_int()>saved.Application.VerCode.to_int() else saved

static func delta(local:Dictionary,server:Dictionary,plan:Dictionary={}) -> Dictionary:
	var changes := {"File":[],"Zip":[]}
	for tag in ["File","Zip"]:
		var old := {}
		for row in local.get(tag,[]):
			if not old.has(row.ID):
				old[row.ID] = row.MD5
		for row in server[tag]:
			if tag=="Zip" and plan.get("archives",{}).has(row.Name):
				var digest = plan.archives[row.Name]
				if digest!=null:
					var archive:Dictionary = row.duplicate()
					archive.NativeSha256 = digest
					changes.Zip.append(archive)
			elif old.get(row.ID)!=row.MD5:
				changes[tag].append(row.duplicate())
	changes.File.append_array(plan.get("files",[]))
	return changes

# A browser manifest enumerates map keys, while the native release uses
# directories. An empty web index must not fall through to a native path.
static func missing_maps(manifest:Dictionary,maps:Dictionary,root:String,web_maps=null) -> Array:
	var pattern := RegEx.create_from_string("Resources/Map/(\\w+)/Image")
	var missing := []
	for pack in manifest.Zip:
		if not pack.IsMap or not maps.has(str(pack.Flag)):
			continue
		var matched := pattern.search(maps[str(pack.Flag)].ImageFolder)
		var key := matched.get_string(1) if matched else ""
		var present:bool = web_maps.has(key.to_lower()) if web_maps!=null else DirAccess.dir_exists_absolute(root.path_join("Data/Resources/Map").path_join(key))
		if not present:
			missing.append(pack)
	return missing
