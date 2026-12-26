extends Node
## Test der Vorschaubilder und Filme je Sprache (docs/sprachen.md, „Bilder und Filme“):
##   godot --headless --path . res://tools/sprachbilder_test.tscn
## Prüft: Jeder sieht die Fassung seiner eigenen Menüsprache; gibt es keine, die vorhandene. Eine neue Sprache
## braucht nur Dateien, im Spiel und auf dem Server. Deutsch sieht nie eine fremde Fassung.
## Endet mit 0 (alles gut) oder 1.

const LoadingClip := preload("res://ui/loading_clip.gd")
const MinigameRegistry := preload("res://core/minigame_registry.gd")
const FOLDER := "user://sprachbilder_test/"
const PICTURE_DIR := "res://assets/modi/"

var _failed := 0
var _checks := 0


func _ready() -> void:
	PreviewVideos.auto_sync = false
	PreviewVideos._available.clear()
	_clean(FOLDER)
	_test_german()
	_test_english()
	_test_mode_menu()
	_test_new_language()
	_test_server_videos()
	PreviewVideos._available.clear()
	Languages.read_folders()
	Languages.apply(Languages.ORIGINAL)
	_clean(FOLDER)
	print("%d Prüfungen, %d Fehler" % [_checks, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _equal(value: Variant, wanted: Variant, what: String) -> void:
	_checks += 1
	if value != wanted:
		_failed += 1
		printerr("FEHLER: %s: %s statt %s" % [what, value, wanted])


## Alle Minispiele samt Mutationen als [info, Mutation oder null, Name der Datei].
func _entries() -> Array:
	var result := []
	for info: MinigameInfo in MinigameRegistry.all_infos():
		result.append([info, null, info.id])
		for mutation in info.mutations:
			result.append([info, mutation, info.id + "-" + mutation.id])
	return result


## Der erwartete Clip: zuerst der Mutation, dann des Minispiels, jeweils zuerst in der Sprache.
func _wanted_clip(entry: Array, language: String) -> String:
	for video_name: String in [entry[2], entry[0].id]:
		for folder: String in ([language + "/", ""] if language != "" else [""]):
			var path: String = LoadingClip.CLIP_DIR + folder + video_name + ".ogv"
			if ResourceLoader.exists(path):
				return path
	return ""


func _picture(info: MinigameInfo, mutation: MutationInfo) -> String:
	var picture := info.get_preview(mutation.id if mutation else "")
	return picture.resource_path if picture else ""


func _test_german() -> void:
	Languages.apply("de")
	for entry: Array in _entries():
		_equal(LoadingClip.clip_path(entry[0], entry[1]), _wanted_clip(entry, ""), "deutsch, Clip " + entry[2])
		var path: String = PICTURE_DIR + entry[2] + ".webp"
		_equal(_picture(entry[0], entry[1]), path if ResourceLoader.exists(path) else "", "deutsch, Bild " + entry[2])


func _test_english() -> void:
	Languages.apply("en")
	var clips := 0
	var pictures := 0
	for entry: Array in _entries():
		var clip := LoadingClip.clip_path(entry[0], entry[1])
		_equal(clip, _wanted_clip(entry, "en"), "englisch, Clip " + entry[2])
		clips += int(clip.contains("/en/"))
		var path: String = PICTURE_DIR + entry[2] + ".webp"
		var own: String = PICTURE_DIR + "en/" + entry[2] + ".webp"
		var picture := _picture(entry[0], entry[1])
		_equal(picture, own if ResourceLoader.exists(own) else (path if ResourceLoader.exists(path) else ""), "englisch, Bild " + entry[2])
		pictures += int(picture.contains("/en/"))
	# Diese Modi versteht man nur mit ihrem Text: Dort muss es die englische Fassung geben
	for id: String in ["fast_typers", "wissensabfrage", "spelling_bee", "pointen_battle", "kritzel_raten", "mongo_date"]:
		var info := MinigameRegistry.get_info(id)
		_equal(LoadingClip.clip_path(info, null), LoadingClip.CLIP_DIR + "en/" + id + ".ogv", "englischer Clip " + id)
	_equal(_picture(MinigameRegistry.get_info("wissensabfrage"), null), PICTURE_DIR + "en/wissensabfrage.webp", "englisches Bild")
	# Ohne eigene Fassung die vorhandene
	_equal(LoadingClip.clip_path(MinigameRegistry.get_info("kartrennen"), null), LoadingClip.CLIP_DIR + "kartrennen.ogv", "Rückfall Clip")
	_equal(_picture(MinigameRegistry.get_info("kartrennen"), null), PICTURE_DIR + "kartrennen.webp", "Rückfall Bild")
	_equal(clips > 0 and pictures > 0, true, "englische Fassungen benutzt")
	# Der Ladescreen spielt sie wirklich
	var box: HBoxContainer = LoadingClip.create(MinigameRegistry.get_info("fast_typers"), null)
	add_child(box)
	_equal(box.player != null and box.player.stream.resource_path == LoadingClip.CLIP_DIR + "en/fast_typers.ogv", true, "Ladescreen englisch")
	box.free()


## Keine Fassung ohne Sprache, kein Bild ohne Modus, und jede hat eine Fassung für alle anderen.
func _test_mode_menu() -> void:
	for language in DirAccess.get_directories_at(PICTURE_DIR):
		_equal(Languages.exists(language) and language != Languages.ORIGINAL, true, "Sprache zu assets/modi/" + language)
		for file in DirAccess.get_files_at(PICTURE_DIR + language):
			if file.ends_with(".webp"):
				_equal(ResourceLoader.exists(PICTURE_DIR + file), true, "Bild für alle zu %s/%s" % [language, file])


## Eine Sprache, die der Code nicht kennt: ohne Dateien alles wie bisher, mit Datei sofort diese.
func _test_new_language() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER + "locale/fr")
	FileAccess.open(FOLDER + "locale/fr/language.json", FileAccess.WRITE).store_string('{"id": "fr", "name": "Test", "finished": true}')
	Languages.read_folders([Languages.FOLDER, FOLDER + "locale"])
	Languages.apply("fr")
	_equal(Languages.active(), "fr", "Testsprache")
	for entry: Array in _entries():
		_equal(LoadingClip.clip_path(entry[0], entry[1]), _wanted_clip(entry, ""), "neue Sprache ohne Dateien, Clip " + entry[2])
	_equal(_picture(MinigameRegistry.get_info("wissensabfrage"), null), PICTURE_DIR + "wissensabfrage.webp", "neue Sprache ohne Dateien, Bild")
	var film := FileAccess.get_file_as_bytes(LoadingClip.CLIP_DIR + "sumo_ring.ogv")
	DirAccess.make_dir_recursive_absolute(FOLDER + "clips/fr")
	FileAccess.open(FOLDER + "clips/a.ogv", FileAccess.WRITE).store_buffer(film)
	_equal(Languages.localized(FOLDER + "clips/a.ogv"), FOLDER + "clips/a.ogv", "Datei nur für alle")
	FileAccess.open(FOLDER + "clips/fr/a.ogv", FileAccess.WRITE).store_buffer(film)
	_equal(Languages.localized(FOLDER + "clips/a.ogv"), FOLDER + "clips/fr/a.ogv", "Datei der neuen Sprache")
	Languages.apply("en")
	_equal(Languages.localized(FOLDER + "clips/a.ogv"), FOLDER + "clips/a.ogv", "fremde Fassung für Englisch")


## Vorschauvideos vom Server heißen <Name>_<Sprache>.
func _test_server_videos() -> void:
	var typers := MinigameRegistry.get_info("fast_typers")
	var sumo := MinigameRegistry.get_info("sumo_ring")
	PreviewVideos._available = { "fast_typers": "user://a", "sumo_ring": "user://b", "sumo_ring_fr": "user://c" }
	Languages.apply("en")
	_equal(LoadingClip.clip_path(typers, null), LoadingClip.CLIP_DIR + "en/fast_typers.ogv", "englischer Clip vor deutschem Servervideo")
	_equal(LoadingClip.clip_path(sumo, null), "user://b", "Servervideo für alle")
	PreviewVideos._available["fast_typers_en"] = "user://d"
	_equal(LoadingClip.clip_path(typers, null), "user://d", "englisches Servervideo")
	Languages.apply("fr")
	_equal(LoadingClip.clip_path(sumo, null), "user://c", "Servervideo der neuen Sprache")
	_equal(LoadingClip.clip_path(typers, null), "user://a", "Servervideo als Rückfall")
	Languages.apply("de")
	_equal(LoadingClip.clip_path(typers, null), "user://a", "deutsches Servervideo")
	_equal(LoadingClip.clip_path(sumo, null), "user://b", "deutsches Servervideo sumo_ring")


func _clean(folder: String) -> void:
	for sub in DirAccess.get_directories_at(folder):
		_clean(folder + sub + "/")
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + file)
	DirAccess.remove_absolute(folder)
