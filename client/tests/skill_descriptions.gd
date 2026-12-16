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
	var trained := 0
	var repeated := 0
	var failures := []
	while samples.get_position()<samples.get_length():
		var row:Dictionary = JSON.parse_string(samples.get_line())
		var id := int(row.id)
		var level := int(row.level)
		var props:Dictionary = book.properties(id,level)
		var lines := []
		var support := {}
		if row.has("opens"):
			var learned := [{2:64,3:1},{2:828,3:1},{2:1203,3:1}]
			support = book.support(learned,3,1)
		elif row.has("source"):
			var learned := [{2:int(row.source),3:1,6:int(row.rank)-1}]
			support = book.support(learned,int(row.faction),int(row.route))
			trained += 1
		formatter.skill_lines(book.skill(id),props,level,book,symbols,lines,support)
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
		if row.has("opens"):
			# Track this known difference separately from exact matches.
			var reference := [190,241,230,281,270,321]
			var caption := "Cự ly di chuyển tối đa: "
			assert(id==64 and int(row.opens)*2+level-1==repeated)
			assert(expected[0].contains(caption+str(reference[repeated])))
			assert(actual[0].contains(caption+str([190,221][level-1])))
			repeated += 1
			continue
		assert(actual==expected,str([row.get("source"),id,level,actual,expected]))
		count += 1
	assert(repeated==6 and trained==941 and count-trained==5857 and failures==[1,5,10])
	print("Skill 64 over three opens: source 190/241, 230/281, 270/321. Local 190/221 throughout.")
	print("PASS skill labels ",count,", including trained and filtered ",trained,", reference exceptions at skill 1407 levels ",failures)
