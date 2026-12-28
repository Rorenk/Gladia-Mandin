extends PanelContainer
class_name InventarioUI

signal arrasto_iniciado(mobilia: mobiliaRS)
signal arrasto_terminado(mobilia: mobiliaRS)

const TAM_SLOT := Vector2(35, 35)
const COLUNAS := 4
const SLOTS_MINIMOS := 8

const PAL_ESCURO    := Color("#110b28")
const PAL_ROXO_ESC  := Color("#3c2c43")
const PAL_ROXO_MED  := Color("#5f446b")
const PAL_LILAS     := Color("#9a7ba9")
const PAL_CREME     := Color("#fddfb6")
const PAL_DOURADO   := Color("#ffc944")

const COR_PAINEL := Color(PAL_ESCURO, 0.96)
const COR_BORDA := PAL_LILAS
const COR_SLOT := PAL_ROXO_ESC
const COR_SLOT_HOVER := PAL_ROXO_MED
const COR_SLOT_PRESS := PAL_ESCURO
const COR_SLOT_VAZIO := Color(PAL_ROXO_ESC, 0.55)
const COR_BORDA_SLOT := PAL_ROXO_MED
const COR_BORDA_HOVER := PAL_DOURADO
const COR_TEXTO := PAL_CREME
const COR_TEXTO_SUAVE := PAL_LILAS

var _grade: GridContainer
var _fantasma: TextureRect
var _arrastando: mobiliaRS = null

func _estilo(cor: Color, borda: Color, raio: int, esp_borda: int, margem: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.border_color = borda
	s.set_corner_radius_all(raio)
	s.set_border_width_all(esp_borda)
	if margem > 0:
		s.set_content_margin_all(margem)
	return s

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_stylebox_override("panel", _estilo(COR_PAINEL, COR_BORDA, 10, 2, 12))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	var cabecalho := HBoxContainer.new()
	cabecalho.add_theme_constant_override("separation", 4)
	vbox.add_child(cabecalho)

	var titulo := Label.new()
	titulo.text = "INVENTARIO"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_color_override("font_color", COR_TEXTO)
	titulo.add_theme_font_size_override("font_size", 14)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecalho.add_child(titulo)
	var botao_fechar := Button.new()
	botao_fechar.text = "X"
	botao_fechar.custom_minimum_size = Vector2(22, 22)
	botao_fechar.add_theme_font_size_override("font_size", 11)
	botao_fechar.add_theme_color_override("font_color", COR_TEXTO)
	botao_fechar.add_theme_color_override("font_hover_color", PAL_DOURADO)
	botao_fechar.add_theme_stylebox_override("normal", _estilo(PAL_ROXO_ESC, PAL_LILAS, 4, 1))
	botao_fechar.add_theme_stylebox_override("hover", _estilo(PAL_ROXO_MED, PAL_DOURADO, 4, 1))
	botao_fechar.pressed.connect(hide)
	cabecalho.add_child(botao_fechar)

	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", _estilo(COR_BORDA_SLOT, COR_BORDA_SLOT, 0, 0))
	sep.add_theme_constant_override("separation", 2)
	vbox.add_child(sep)

	_grade = GridContainer.new()
	_grade.columns = COLUNAS
	_grade.add_theme_constant_override("h_separation", 6)
	_grade.add_theme_constant_override("v_separation", 6)
	var grade_centralizada := CenterContainer.new()
	grade_centralizada.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grade_centralizada.add_child(_grade)
	vbox.add_child(grade_centralizada)

	var dica := Label.new()
	dica.text = "ARRASTE UM MOVEL PARA A SALA"
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dica.add_theme_color_override("font_color", COR_TEXTO_SUAVE)
	dica.add_theme_font_size_override("font_size", 9)
	vbox.add_child(dica)

	var camada := CanvasLayer.new()
	camada.layer = 50
	add_child(camada)
	_fantasma = TextureRect.new()
	_fantasma.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fantasma.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fantasma.stretch_mode = TextureRect.STRETCH_SCALE
	_fantasma.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fantasma.modulate = Color(1, 1, 1, 0.8)
	_fantasma.visible = false
	camada.add_child(_fantasma)

	visibility_changed.connect(_ao_mudar_visibilidade)
	atualizar()

func _ao_mudar_visibilidade() -> void:
	if visible:
		atualizar()

func atualizar() -> void:
	if _grade == null:
		return
	for filho in _grade.get_children():
		_grade.remove_child(filho)
		filho.queue_free()

	for m in GameState.inventario:
		_grade.add_child(_criar_slot(m))

	var total := maxi(SLOTS_MINIMOS, ceili(GameState.inventario.size() / float(COLUNAS)) * COLUNAS)
	for i in range(GameState.inventario.size(), total):
		_grade.add_child(_criar_slot_vazio())

func _criar_slot(m: mobiliaRS) -> Button:
	var b := Button.new()
	b.set_meta("mobilia_recurso", m)
	b.custom_minimum_size = TAM_SLOT
	b.icon = m.icone if m.icone else m.textura
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", int(TAM_SLOT.x) - 16)
	b.tooltip_text = GameState.texto_sem_acentos(m.nome)
	b.tooltip_text += "\nCLIQUE DIREITO PARA VENDER POR DINHEIRO %d" % m.preco_venda
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", _estilo(COR_SLOT, COR_BORDA_SLOT, 6, 2, 8))
	b.add_theme_stylebox_override("hover", _estilo(COR_SLOT_HOVER, COR_BORDA_HOVER, 6, 2, 8))
	b.add_theme_stylebox_override("pressed", _estilo(COR_SLOT_PRESS, COR_BORDA_HOVER, 6, 2, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.button_down.connect(_iniciar_arrasto.bind(m))
	b.gui_input.connect(_ao_input_item.bind(m))
	return b

func obter_slot_mobilia(m: mobiliaRS) -> Button:
	if m == null or _grade == null:
		return null
	for filho in _grade.get_children():
		if filho is Button and filho.get_meta("mobilia_recurso", null) == m:
			return filho as Button
	return null

func iniciar_arrasto_tutorial(m: mobiliaRS) -> bool:
	if not visible or m == null or not GameState.inventario.has(m) or obter_slot_mobilia(m) == null:
		return false
	_iniciar_arrasto(m)
	return true

func _ao_input_item(event: InputEvent, m: mobiliaRS) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if GameState.vender_mobilia(m):
			atualizar()

func _criar_slot_vazio() -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = TAM_SLOT
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _estilo(COR_SLOT_VAZIO, COR_BORDA_SLOT, 6, 1))
	return p

func _iniciar_arrasto(m: mobiliaRS) -> void:
	_arrastando = m
	_fantasma.texture = m.textura if m.textura else m.icone
	var tam := Vector2(64, 64)
	if _fantasma.texture:
		tam = _fantasma.texture.get_size() * m.escala
	var cam := get_viewport().get_camera_2d()
	if cam:
		tam *= cam.zoom
	_fantasma.size = tam
	_fantasma.visible = true
	arrasto_iniciado.emit(m)

func _process(_delta: float) -> void:
	if _arrastando == null:
		return
	_fantasma.position = get_viewport().get_mouse_position() - _fantasma.size / 2.0
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var m := _arrastando
		_arrastando = null
		_fantasma.visible = false
		arrasto_terminado.emit(m)
