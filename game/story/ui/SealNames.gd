extends RefCounted

const NAME_FONT_PATH := "res://assets/fonts/chongxi.otf"
const SEAL_SPELLINGS := {"秦舞阳": "秦舞陽", "卫尉": "衛尉"}

static var _name_font: FontFile


static func name_font() -> FontFile:
	if _name_font == null:
		if FileAccess.file_exists(NAME_FONT_PATH):
			_name_font = FontFile.new()
			_name_font.data = FileAccess.get_file_as_bytes(NAME_FONT_PATH)
		elif ResourceLoader.exists(NAME_FONT_PATH, "FontFile"):
			_name_font = load(NAME_FONT_PATH) as FontFile
	return _name_font


static func seal_spelling(name_text: String) -> String:
	return SEAL_SPELLINGS.get(name_text, name_text)


static func rich_label(phrase: String, kind: String, size: int, color: Color,
		outline: int, outline_color: Color) -> RichTextLabel:
	var label := preload("res://game/ui/UITheme.gd").rich(kind, size, color)
	label.scroll_active = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_constant_override("outline_size", outline)
	label.add_theme_color_override("font_outline_color", outline_color)
	if phrase != "":
		label.add_text(phrase)
	return label


const SEAL_FILES := {
	"荆轲": "jingke",
	"秦舞阳": "qinwuyang",
	"太子丹": "dan",
	"高渐离": "gaojianli",
	"田光": "tianguang",
	"樊於期": "fanwuji",
	"蒙嘉": "mengjia",
	"秦王": "king",
	"夏无且": "xiawuju",
	"燕王喜": "yanwang",
	"王翦": "wangjian",
	"司马迁": "simaqian",
	"嬴政": "king",
	"燕丹": "dan",
	"燕太子丹": "dan",
	"太史公": "simaqian",
	"樊于期": "fanwuji"
}
static var _seals := {}


static func stamp_for(speaker: String, vertical: bool = false) -> Texture2D:
	var file: String = SEAL_FILES.get(speaker, "")
	if file == "":
		return null
	if vertical:
		file += "_vertical"
	if not _seals.has(file):
		var path := "res://assets/ui/name_seals/%s.png" % file
		if FileAccess.file_exists(path):
			var png := Image.new()
			if png.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
				_seals[file] = ImageTexture.create_from_image(png)
		elif ResourceLoader.exists(path, "Texture2D"):
			_seals[file] = load(path) as Texture2D
	return _seals.get(file) as Texture2D
