extends RefCounted

# Compare visible text, including blank lines, and the foreground color of
# each non-space run. Nested identical colors need no extra paint transition.
static func rendered(value:String,tags:RegEx) -> Array:
	var colors := ["#ffffff"]
	var runs := []
	var text := ""
	for match_data in tags.search_all(value.replace("<br>","\n").replace("<enter>","\n")):
		var part := match_data.get_string()
		if part.begins_with("<color="):
			colors.append(match_data.get_string(1).to_lower())
		elif part=="</color>":
			if colors.size()>1:
				colors.pop_back()
		else:
			text += part
			if not part.strip_edges().is_empty() and (runs.is_empty() or runs.back()[1]!=colors.back()):
				runs.append([text.length()-part.lstrip(" \n\t").length(),colors.back()])
	return [text,runs]

static func check(path:String,formatter,book,symbols:Dictionary):
	var tags := RegEx.create_from_string("<color=([^>]+)>|</color>|[^<]+|<")
	var samples := FileAccess.open(path,FileAccess.READ)
	var count := 0
	var failures := []
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var id := int(row.id)
		var level := int(row.level)
		var props:Dictionary = book.properties(id,level)
		var lines := []
		formatter.skill_lines(book.skill(id),props,level,book,symbols,lines)
		if row.has("error"):
			# The reference throws at property 223. Preserve the other fields
			# and report this separately instead of counting a matching tooltip.
			assert(id==1407 and row.error=="FormatException" and props.has(223))
			assert(lines.size()==2 and lines[1][0]=="Tỷ lệ đánh trúng: +500%")
			failures.append(level)
			continue
		var rows := PackedStringArray()
		for line in lines:
			var text:String = line[2] if line.size()>2 else line[0]
			rows.append(text if line[1]=="ffffff" else "<color=#%s>%s</color>"%[line[1],text])
		var actual := rendered("\n".join(rows),tags)
		var expected := rendered(row.label,tags)
		assert(actual==expected,str([id,level,actual,expected]))
		count += 1
	assert(count==5857 and failures==[1,5,10])
	print("PASS skill labels ",count,", reference exceptions at skill 1407 levels ",failures)
