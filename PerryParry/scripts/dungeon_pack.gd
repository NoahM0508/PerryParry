extends RefCounted
## Optional purchased art. Source checkouts without it use the free atlas.
const ROOT := "res://PerryParry/assets/tiles/Dungeon/Dungeon/"

static func sheet(file: String) -> Texture2D:
	var path := ROOT + file + ".png"
	return load(path) if ResourceLoader.exists(path) else null
