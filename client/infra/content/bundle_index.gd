extends RefCounted
const Release = preload("res://infra/content/release_xml.gd")

static func attribute(xml:XMLParser,key:String) -> String:
	return xml.get_named_attribute_value(key) if xml.has_attribute(key) else ""

static func digest(text:String) -> bool:
	return text.length()==64 and text.to_lower()==text and text.is_valid_hex_number(false) and not text.begins_with("-") and not text.begins_with("+")

static func parse(buffer:PackedByteArray,legacy:Dictionary,platform:String,version:String):
	var xml := XMLParser.new()
	if legacy.is_empty() or xml.open_buffer(buffer)!=OK:
		return null
	var seen := {}
	var archives := {}
	for item in legacy.File:
		seen[item.Name.to_lower()] = true
	for item in legacy.Zip:
		if item.IsFistDownload and not item.IsMap:
			archives[item.Name] = true
	var pattern := RegEx.create_from_string("\\AData/(?:[A-Za-z0-9_ .()-]+/)*[A-Za-z0-9_ .()-]+\\.unity3d\\z")
	var groups := {}
	var found := false
	var stack := []
	var current := ""
	while true:
		var status := xml.read()
		if status==ERR_FILE_EOF:
			break
		if status!=OK:
			return null
		if xml.get_node_type()==XMLParser.NODE_ELEMENT_END:
			if stack.is_empty() or stack.pop_back()!=xml.get_node_name():
				return null
		elif xml.get_node_type()==XMLParser.NODE_ELEMENT:
			var tag := xml.get_node_name()
			stack.append(tag)
			if stack.size()==2 and tag=="NativeBundles":
				if found or attribute(xml,"Schema")!="1" or attribute(xml,"Platform")!=platform or attribute(xml,"Version")!=version:
					return null
				found = true
			elif stack.size()==3 and stack[1]=="NativeBundles" and tag=="Group":
				current = attribute(xml,"Name")
				var hash := attribute(xml,"Sha256")
				if not archives.has(current) or groups.has(current) or not digest(hash):
					return null
				groups[current] = {"digest":hash,"members":[]}
			elif stack.size()==4 and stack[1]=="NativeBundles" and stack[2]=="Group" and tag=="Bundle":
				var path := attribute(xml,"Name")
				var hash := attribute(xml,"Sha256")
				var size := attribute(xml,"Size")
				if not pattern.search(path) or seen.has(path.to_lower()) or not digest(hash) or not Release.integer(size) or size.to_int()<=0:
					return null
				for segment in path.split("/"):
					if segment.ends_with(".") or segment.ends_with(" "):
						return null
				seen[path.to_lower()] = true
				groups[current].members.append({"Name":path,"NativeSha256":hash,"FileSize":size.to_int()})
			if xml.is_empty():
				stack.pop_back()
	for group in groups.values():
		if group.members.is_empty():
			return null
	return groups if found and stack.is_empty() else null

static func matches(path:String,hash:String,size:int) -> bool:
	var file := FileAccess.open(path,FileAccess.READ)
	if not file:
		return false
	var length := file.get_length()
	file.close()
	return length==size and FileAccess.get_sha256(path)==hash.to_lower()

static func plan(groups:Dictionary,root:String,local:Dictionary) -> Dictionary:
	var result := {"archives":{},"files":[]}
	var installed := {}
	for archive in local.get("Zip",[]):
		if archive.MD5!="PENDING":
			installed[archive.Name] = true
	for key in groups:
		var group:Dictionary = groups[key]
		var active := installed.has(key)
		var missing := []
		for member in group.members:
			var path := root.path_join(member.Name)
			if FileAccess.file_exists(path):
				active = true
			if not matches(path,member.NativeSha256,member.FileSize):
				missing.append(member.duplicate())
		result.archives[key] = null if active else group.digest
		if active:
			result.files.append_array(missing)
	return result

static func install(staged:String,destination:String,hash:String,size:int,review:Dictionary={}) -> bool:
	if not matches(staged,hash,size):
		return false
	if review.get("required_zip",false) and not preload("res://infra/content/archive.gd").readable(staged):
		review.archive_error = true
		return false
	if DirAccess.make_dir_recursive_absolute(destination.get_base_dir())!=OK:
		return false
	return DirAccess.rename_absolute(staged,destination)==OK
