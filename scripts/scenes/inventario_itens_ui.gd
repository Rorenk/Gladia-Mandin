extends PanelContainer
class_name InventarioItensUI
## Inventário de itens somente leitura: os slots não podem ser arrastados.
## Ao passar o mouse sobre um item, mostra a card_description dele.

const TAM_SLOT := Vector2(35, 35)
const COLUNAS := 4
const SLOTS_MINIMOS := 8
const TEXTO_PADRAO := "PASSE O MOUSE SOBRE UM ITEM"

const PAL_ESCURO    := Color("#110b28")
const PAL_ROXO_ESC  := Color("#3c2c43")
const PAL_ROXO_MED  := Color("#5f446b")
const PAL_LILAS     := Color("#9a7ba9")
const PAL_CREME     := Color("#fddfb6")
const PAL_DOURADO   := Color("#ffc944")

const COR_PAINEL := Color(PAL_ESCURO, 0.96)
const COR_SLOT_VAZIO := Color(PAL_ROXO_ESC, 0.55)

var _grade: GridContainer
var _descricao: Label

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
	add_theme_stylebox_override("panel", _estilo(COR_PAINEL, PAL_LILAS, 10, 2, 12))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	var cabecalho := HBoxContainer.new()
	cabecalho.add_theme_constant_override("separation", 4)
	vbox.add_child(cabecalho)

	var titulo := Label.new()
	titulo.text = "INVENTARIO DE ITENS"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_color_override("font_color", PAL_CREME)
	titulo.add_theme_font_size_override("font_size", 14)
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecalho.add_child(titulo)
	var botao_fechar := Button.new()
	botao_fechar.text = "X"
	botao_fechar.custom_minimum_size = Vector2(22, 22)
	botao_fechar.add_theme_font_size_override("font_size", 11)
	botao_fechar.add_theme_color_override("font_color", PAL_CREME)
	botao_fechar.add_theme_color_override("font_hover_color", PAL_DOURADO)
	botao_fechar.add_theme_stylebox_override("normal", _estilo(PAL_ROXO_ESC, PAL_LILAS, 4, 1))
	botao_fechar.add_theme_stylebox_override("hover", _estilo(PAL_ROXO_MED, PAL_DOURADO, 4, 1))
	botao_fechar.pressed.connect(hide)
	cabecalho.add_child(botao_fechar)

	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", _estilo(PAL_ROXO_MED, PAL_ROXO_MED, 0, 0))
	sep.add_theme_constant_override("separation", 2)
	vbox.add_child(sep)

	_grade = GridContainer.new()
	_grade.columns = COLUNAS
	_grade.add_theme_constant_override("h_separation", 6)
	_grade.add_theme_constant_override("v_separation", 6)
	vbox.add_child(_grade)

	# Largura fixa para a descrição quebrar linha sem esticar o painel.
	var largura := COLUNAS * TAM_SLOT.x + (COLUNAS - 1) * 6.0
	_descricao = Label.new()
	_descricao.custom_minimum_size = Vector2(largura, 0)
	_descricao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_descricao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_descricao.add_theme_color_override("font_color", PAL_LILAS)
	_descricao.add_theme_font_size_override("font_size", 9)
	_descricao.text = TEXTO_PADRAO
	vbox.add_child(_descricao)

	visibility_changed.connect(_ao_mudar_visibilidade)
	atualizar()

func _ao_mudar_visibilidade() -> void:
	if visible:
		atualizar()

func atualizar() -> void:
	if _grade == null:
		return
	_mostrar_descricao(null)
	for filho in _grade.get_children():
		_grade.remove_child(filho)
		filho.queue_free()

	for item in GameState.inventario_itens:
		_grade.add_child(_criar_slot(item))

	var total := maxi(SLOTS_MINIMOS, ceili(GameState.inventario_itens.size() / float(COLUNAS)) * COLUNAS)
	for i in range(GameState.inventario_itens.size(), total):
		_grade.add_child(_criar_slot_vazio())

func _criar_slot(item: CardResource) -> Panel:
	# Panel (e não Button): não há clique nem arrasto, só hover.
	var p := Panel.new()
	p.custom_minimum_size = TAM_SLOT
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.add_theme_stylebox_override("panel", _estilo(PAL_ROXO_ESC, PAL_ROXO_MED, 6, 2))

	var icone := TextureRect.new()
	icone.texture = item.card_art
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icone.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	p.add_child(icone)

	p.mouse_entered.connect(_ao_entrar_slot.bind(p, item))
	p.mouse_exited.connect(_ao_sair_slot.bind(p))
	return p

func _criar_slot_vazio() -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = TAM_SLOT
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _estilo(COR_SLOT_VAZIO, PAL_ROXO_MED, 6, 1))
	return p

func _ao_entrar_slot(slot: Panel, item: CardResource) -> void:
	slot.add_theme_stylebox_override("panel", _estilo(PAL_ROXO_MED, PAL_DOURADO, 6, 2))
	_mostrar_descricao(item)

func _ao_sair_slot(slot: Panel) -> void:
	slot.add_theme_stylebox_override("panel", _estilo(PAL_ROXO_ESC, PAL_ROXO_MED, 6, 2))
	_mostrar_descricao(null)

func _mostrar_descricao(item: CardResource) -> void:
	if _descricao == null:
		return
	if item == null:
		_descricao.text = TEXTO_PADRAO
		_descricao.add_theme_color_override("font_color", PAL_LILAS)
	else:
		_descricao.text = GameState.texto_sem_acentos(item.card_description)
		_descricao.add_theme_color_override("font_color", PAL_CREME)
