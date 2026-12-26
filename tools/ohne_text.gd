extends Node
## Blendet für Aufnahmen allen lesbaren Text aus (--ohne-text in tools/lade_clip.gd und tools/modus_schau.gd): Anzeigen
## werden aus dem Bild geschoben, Schrift in der Welt ist unsichtbar. Spielernamen und Zahlen bleiben. So reicht ein Film
## oder Bild für alle Sprachen (docs/sprachen.md, „Bilder und Filme“).

var _labels: Array[WeakRef] = []
var _layers: Array[WeakRef] = []
var _word := RegEx.create_from_string("\\p{L}{2,}")


func _init() -> void:
	process_priority = 5000 # nach dem Spiel, das seine Anzeigen selbst wieder zeigt
	process_mode = Node.PROCESS_MODE_ALWAYS


func _enter_tree() -> void:
	get_tree().node_added.connect(_note)
	for node in get_tree().root.find_children("*", "", true, false):
		_note(node)


func _note(node: Node) -> void:
	if node is Label3D:
		_labels.append(weakref(node))
	elif node is CanvasLayer:
		_layers.append(weakref(node))


func _process(_delta: float) -> void:
	for entry in _layers:
		var layer: CanvasLayer = entry.get_ref()
		if layer:
			layer.offset = Vector2(0, 6000)
	var names: Array = NetworkManager.players.values().map(func(player: Dictionary) -> String: return player["name"])
	for entry in _labels:
		var label: Label3D = entry.get_ref()
		if label:
			label.layers = 0 if _word.search(label.text) and not names.has(label.text) else 1
