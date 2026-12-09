extends CanvasLayer
## Menu de pause global (autoload). ESC abre/fecha nas cenas listadas abaixo.

const CENA_MENU := "res://scenes/main_menu.tscn"
const CENAS_COM_PAUSE := [
	"res://scenes/battle.tscn",
	"res://scenes/training.tscn",
	"res://scenes/loja_scenes/loja_mandinhos.tscn",
	"res://scenes/loja_scenes/loja_itens.tscn",
	"res://scenes/loja_scenes/loja_mobilia.tscn",
]

var _fundo: ColorRect

func _ready() -> void:
	layer = 120   # acima de todos os outros painéis do jogo
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_montar()

func _montar() -> void:
	# Escurece a tela e bloqueia cliques no jogo enquanto pausado.
	_fundo = ColorRect.new()
	_fundo.color = Color(0, 0, 0, 0.6)
	_fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_fundo)
	_fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro := CenterContainer.new()
	_fundo.add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", ConfirmacaoBatalhaPanel.estilo(Color("#110b28", 0.96), Color("#9a7ba9"), 8, 2, 12))
	centro.add_child(painel)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(200, 0)
	vbox.add_theme_constant_override("separation", 8)
	painel.add_child(vbox)

	var titulo := Label.new()
	titulo.text = "JOGO PAUSADO"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_color_override("font_color", Color("#ffc944"))
	titulo.add_theme_font_size_override("font_size", 15)
	vbox.add_child(titulo)

	var continuar := ConfirmacaoBatalhaPanel.criar_botao("CONTINUAR")
	continuar.pressed.connect(despausar)
	vbox.add_child(continuar)

	var voltar := ConfirmacaoBatalhaPanel.criar_botao("VOLTAR AO MENU INICIAL")
	voltar.pressed.connect(_voltar_ao_menu)
	vbox.add_child(voltar)

# _unhandled_input: diálogos que já usam ESC (ex.: descarte na loja) têm prioridade.
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		return
	if visible:
		despausar()
	else:
		if _fechar_interface_aberta():
			get_viewport().set_input_as_handled()
			return
		if _fechar_loja():
			get_viewport().set_input_as_handled()
			return
		if not _pode_pausar():
			return
		pausar()
	get_viewport().set_input_as_handled()

func _fechar_interface_aberta() -> bool:
	var cena := get_tree().current_scene
	if cena != null and cena.has_method("fechar_interface_com_escape"):
		return bool(cena.call("fechar_interface_com_escape"))
	return false

func _fechar_loja() -> bool:
	var cena := get_tree().current_scene
	if cena == null:
		return false
	var caminho := cena.scene_file_path
	if caminho in [
		"res://scenes/loja_scenes/loja_mandinhos.tscn",
		"res://scenes/loja_scenes/loja_itens.tscn",
		"res://scenes/loja_scenes/loja_mobilia.tscn",
	]:
		get_tree().change_scene_to_file("res://scenes/training.tscn")
		return true
	return false

func _pode_pausar() -> bool:
	var cena := get_tree().current_scene
	return cena != null and cena.scene_file_path in CENAS_COM_PAUSE

func pausar() -> void:
	visible = true
	get_tree().paused = true

func despausar() -> void:
	visible = false
	get_tree().paused = false

func _voltar_ao_menu() -> void:
	despausar()
	GameState.resetar()
	LojaGlobal.sortear_loja()   # nova partida, nova loja
	get_tree().change_scene_to_file(CENA_MENU)
