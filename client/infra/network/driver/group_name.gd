extends RefCounted

# .NET tests each UTF-16 code unit. Neither surrogate of a supplementary
# character is a word character, even for letters and decimal digits.
static func has_word(title:String) -> bool:
	var word := RegEx.create_from_string(r"(?![\x{10000}-\x{10ffff}])[\p{L}\p{Mn}\p{Nd}\p{Pc}]")
	return word.search(title)!=null
