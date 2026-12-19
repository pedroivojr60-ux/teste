extends Bot
## Bot de teste: sem IA; direção e sprint ditados pelo teste (tools/sprinttest).
var test_wish := Vector3.ZERO
var test_sprint := false

func _think(_delta: float) -> void:
	wish = test_wish

func _get_wish_dir() -> Vector3:
	return test_wish

func _wants_sprint() -> bool:
	return test_sprint
