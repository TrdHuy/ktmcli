extends RefCounted

# No storage or startup hook. Callers own the source and hand over a temporary
# decoded buffer. Consume it even when the XML cannot populate the form.
static func consume(decoded:PackedByteArray) -> Dictionary:
	var text := decoded.get_string_from_utf8()
	decoded.fill(0)
	decoded.clear()
	var end := text.find("-->")
	if end<0:
		return {}
	var body := text.substr(end+3).strip_edges()
	if not body.begins_with("<AccountInfo ") or not body.ends_with("/>"):
		return {}
	var parser := XMLParser.new()
	if parser.open_buffer(body.to_utf8_buffer())!=OK or parser.read()!=OK:
		return {}
	if parser.get_node_type()!=XMLParser.NODE_ELEMENT or parser.get_node_name()!="AccountInfo" or not parser.is_empty():
		return {}
	if not parser.has_attribute("Account") or not parser.has_attribute("Password"):
		return {}
	var fields := {"user":parser.get_named_attribute_value("Account"),"password":parser.get_named_attribute_value("Password")}
	return fields if parser.read()==ERR_FILE_EOF else {}
