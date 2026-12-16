extends RefCounted

# String.is_valid_hex_number also accepts a leading sign. A digest is a
# fixed number of hexadecimal digits, including its first character.
static func valid(value:Variant,digits:=64) -> bool:
	return value is String and value.length()==digits and not value.begins_with("-") \
		and not value.begins_with("+") and value.is_valid_hex_number(false)
