extends SceneTree

## Prints the tower balance table and its outliers. Run from the repository root:
##   godot --headless -s tests/helpers/tower_bench_cli.gd


func _initialize() -> void:
	var bench: GDScript = load("res://tests/helpers/tower_bench.gd")
	var rows: Array[Dictionary] = bench.measure_all()
	print(bench.format_table(rows))
	print("\nOutliers:\n" + "\n".join(bench.find_outliers(rows)))
	quit()
