extends Control

## Team/Faction selection screen

const MAIN_HUB_SCENE = "res://ui/screens/main_hub.tscn"
const FactionCardScene = preload("res://ui/components/faction_card.tscn")

var _light_card
var _dark_card

@onready var title_label: Label = %TitleLabel
@onready var cards_container: HBoxContainer = %CardsContainer


func _ready() -> void:
	_setup_faction_cards()


func _setup_faction_cards() -> void:
	_light_card = FactionCardScene.instantiate()
	cards_container.add_child(_light_card)
	_light_card.setup(SceneManager.Faction.LIGHT)
	_light_card.selected.connect(_on_faction_selected.bind(SceneManager.Faction.LIGHT))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(60, 0)
	cards_container.add_child(spacer)

	_dark_card = FactionCardScene.instantiate()
	cards_container.add_child(_dark_card)
	_dark_card.setup(SceneManager.Faction.DARK)
	_dark_card.selected.connect(_on_faction_selected.bind(SceneManager.Faction.DARK))


func _on_faction_selected(faction: SceneManager.Faction) -> void:
	_apply_side(faction)
	ProgressionManager.save_progression()
	SceneManager.change_scene(MAIN_HUB_SCENE)


func _apply_side(faction: SceneManager.Faction) -> void:
	## The saved side is permanent, so the theme follows it and not the tapped card
	ProgressionManager.choose_side("dark" if faction == SceneManager.Faction.DARK else "light")
	var dark := ProgressionManager.side() == "dark"
	SceneManager.select_faction(SceneManager.Faction.DARK if dark else SceneManager.Faction.LIGHT)
