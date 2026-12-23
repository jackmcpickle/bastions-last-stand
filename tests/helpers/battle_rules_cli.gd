extends SceneTree

## Plays many random battles through BattleRules and prints every broken rule. Run from the
## repository root:
##   godot --headless -s tests/helpers/battle_rules_cli.gd -- levels=1-10 seeds=100-199
## Every seed is played on every level. The exit code is 1 when a rule was broken or the
## game logged an error: Godot carries on after one, so the battle would look fine.


class ErrorCount:
	extends Logger
	var count := 0

	func _log_error(
		_function: String,
		_file: String,
		_line: int,
		_code: String,
		_rationale: String,
		_editor_notify: bool,
		error_type: int,
		_backtraces: Array[ScriptBacktrace]
	) -> void:
		if error_type != ERROR_TYPE_WARNING:
			count += 1


func _initialize() -> void:
	var errors := ErrorCount.new()
	OS.add_logger(errors)
	var args := {"levels": "1-10", "seeds": "100-199"}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.split("=", true, 1)
		if pair.size() == 2:
			args[pair[0]] = pair[1]
	var levels: PackedStringArray = args.levels.split("-")
	var seeds: PackedStringArray = args.seeds.split("-")
	var battles := 0
	var broken := 0
	var seen := {}
	for number in range(int(seeds[0]), int(seeds[-1]) + 1):
		for level in range(int(levels[0]), int(levels[-1]) + 1):
			var battle := BattleRules.play(level, number)
			battles += 1
			for what: String in battle.seen:
				seen[what] = seen.get(what, 0) + battle.seen[what]
			if battle.broken:
				broken += 1
				print(battle.broken)
	print("%d battles, %d broke a rule. Seen: %s" % [battles, broken, seen])
	print("%d errors logged" % errors.count)
	OS.remove_logger(errors)
	quit(int(broken > 0 or errors.count > 0))
