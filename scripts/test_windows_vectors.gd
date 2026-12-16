extends SceneTree

const Producer = preload("client_oracle.gd")
const Reference = preload("windows_vectors.gd")

func _initialize():
	var data := OS.read_string_from_stdin(32768)
	var spec = JSON.parse_string(data)
	if not Reference.check(data) or not Producer.compare(spec):
		quit(1)
		return
	spec.synthetic[0] = spec.synthetic[1]
	if Producer.compare(spec):
		quit(1)
		return
	print("PASS frozen and synthetic replay")
	quit()
