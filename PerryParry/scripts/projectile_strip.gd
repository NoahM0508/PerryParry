extends Sprite2D
## The imported projectile strips are single rows, oriented to the right.
@export var fps := 18.0
var elapsed := 0.0

func _process(delta: float) -> void:
	elapsed += delta
	frame = int(elapsed * fps) % hframes
