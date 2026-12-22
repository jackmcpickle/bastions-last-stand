class_name FieldGuide
extends RefCounted

## The plain explanation of a defense, upgrade or enemy: what it is, how it works and what
## it is good for or how to beat it.
##
## The words are the resource's own `description`. A number the rules also use is written
## as a placeholder that names its key, so the text cannot drift from the data:
## "{pierce}" is the value, "{slow:pct}" a share stored x1000 and "{stun_ms:time}" a time
## in milliseconds. Keys are looked up in the resource's `special`, then its fields.


static func text(data: Resource) -> String:
	var result: String = data.description
	var finder := RegEx.create_from_string("\\{(\\w+)(?::(\\w+))?\\}")
	for found in finder.search_all(result):
		var key := found.get_string(1)
		var value: Variant = data.special.get(key, data.get(key))
		if value != null:
			result = result.replace(found.get_string(), _amount(value, found.get_string(2)))
	return result


static func _amount(value: Variant, unit: String) -> String:
	match unit:
		"pct":
			return "%s%%" % String.num(value / 10.0, 1).trim_suffix(".0")
		"time":
			var seconds := String.num(value / 1000.0, 2).trim_suffix(".0")
			return "%s second%s" % [seconds, "" if seconds == "1" else "s"]
	return str(value)
