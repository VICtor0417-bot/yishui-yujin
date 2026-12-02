extends Node
## Validation stub mirroring the contract of res://game/story/ChapterBase.gd.
## Used ONLY by res://game/story/chapters/validate_chapters.gd so the chapter
## scripts can be checked before (or without) the real stage runtime.

var stage = null
var cutscene = null
var hud = null
var dialogue = null
var caption = null


func build() -> Array:
	return []
