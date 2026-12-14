extends SceneTree


## Import alone does not compile scripts in scenes outside the active flow.
func _initialize() -> void:
	var paths := OS.get_cmdline_user_args()
	if paths.is_empty():
		quit(1)
		return
	for path in paths:
		var resource := load("res://" + path)
		if resource == null or (resource is GDScript and not resource.can_instantiate()):
			push_error("Could not load " + path)
			quit(1)
			return
	print("Verified %d scripts and scenes" % paths.size())
	quit()
