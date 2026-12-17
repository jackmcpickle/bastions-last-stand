extends GutTest

## BalanceConfig to_dict / from_dict / files: every setting survives a round trip, and
## JSON whole numbers load back into int settings as ints.

const FILE := "user://test_balance_config_dict.json"


func after_each() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))


## Every script setting with a value different from its default, by type
func _changed() -> BalanceConfig:
	var config := BalanceConfig.new()
	for key: String in config.to_dict():
		var value: Variant = config.get(key)
		match typeof(value):
			TYPE_INT:
				config.set(key, value + 3)
			TYPE_FLOAT:
				config.set(key, value + 0.5)
			TYPE_BOOL:
				config.set(key, not value)
	return config


func test_to_dict_lists_every_setting_once_by_its_field_name() -> void:
	var config := BalanceConfig.new()

	var keys := config.to_dict().keys()

	assert_eq(keys.size(), 91)
	assert_has(keys, "archer_cost")
	assert_has(keys, "lightning_chain_range")
	assert_has(keys, "wave_10_runners")
	assert_has(keys, "interest_unlocked")


func test_from_dict_of_to_dict_restores_every_changed_setting() -> void:
	var source := _changed()
	var restored := BalanceConfig.new()

	restored.from_dict(source.to_dict())

	assert_eq(restored.to_dict(), source.to_dict())


func test_from_dict_keeps_settings_the_dictionary_leaves_out() -> void:
	var config := BalanceConfig.new()
	var before := config.to_dict()

	config.from_dict({"archer_cost": 55})

	var after := config.to_dict()
	assert_eq(after.archer_cost, 55)
	after.erase("archer_cost")
	before.erase("archer_cost")
	assert_eq(after, before)


func test_from_dict_ignores_unknown_keys() -> void:
	var config := BalanceConfig.new()

	config.from_dict({"not_a_setting": 9})

	assert_eq(config.to_dict(), BalanceConfig.new().to_dict())


func test_file_round_trip_keeps_int_settings_as_ints() -> void:
	var source := _changed()
	assert_eq(source.save_to_file(FILE), OK)
	var loaded := BalanceConfig.new()

	assert_eq(loaded.load_from_file(FILE), OK)

	assert_eq(loaded.to_dict(), source.to_dict())
	assert_eq(typeof(loaded.archer_cost), TYPE_INT)
	assert_eq(typeof(loaded.lightning_chain_range), TYPE_FLOAT)
	assert_eq(typeof(loaded.interest_unlocked), TYPE_BOOL)
