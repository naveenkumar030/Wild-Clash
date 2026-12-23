class_name AnimalPortrait
extends Control

var animal_key: String = ""
var situation_id: String = ""
var side: int = 0
var gold: bool = false
var armor_tier: int = 0

func setup_animal(k: String, p_side: int = 0, p_gold: bool = false, p_armor_tier: int = 0) -> void:
	animal_key = k
	situation_id = ""
	side = p_side
	gold = p_gold
	armor_tier = p_armor_tier
	custom_minimum_size = Vector2(30, 30)
	queue_redraw()

func setup_situation(id: String) -> void:
	animal_key = ""
	situation_id = id
	custom_minimum_size = Vector2(28, 28)
	queue_redraw()

func _draw() -> void:
	var c: Vector2 = size * 0.5
	if not animal_key.is_empty():
		AnimalRenderer.draw_animal(self, animal_key, c.x, c.y, minf(size.x, size.y) * 0.41, side, gold, 0, "", null, 0.0, 1.0, Transform2D.IDENTITY, {}, armor_tier)
	elif not situation_id.is_empty():
		var def: Dictionary = GameData.SITUATIONS.get(situation_id, {})
		var bg: Color = Color(0.055, 0.141, 0.098, 0.85)
		DrawUtil.oval(self, c.x, c.y, 12.5, 12.5, bg, 20)
		DrawUtil.oval_stroke(self, c.x, c.y, 12.0, 12.0, def.get("color", Color.WHITE), 1.5, 20)
		DrawUtil.draw_sit_icon(self, situation_id, c.x, c.y, 10.0)
