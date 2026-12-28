extends PanelContainer
class_name InventarioMandinhosUI
## Inventário de mandinhos: 2 slots de mandinho (em cima) e 2 slots de item (embaixo,
## um por mandinho). Clicar no slot de item de um mandinho abre um mini HUD com os
## itens possuídos; um clique em um deles o equipa.

const TAM_SLOT := Vector2(40, 40)
const TAM_SLOT_MANDINHO := Vector2(78, 40)
const COLUNAS_MINI := 4
const TAM_ITEM_MINI := Vector2(35, 35)
const TEXTO_PADRAO := "PASSE O MOUSE SOBRE UM SLOT"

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
var _mini_hud: PanelContainer = null
var _mini_indice := -1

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
	titulo.text = "MEUS MANDINHOS"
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

	# 2 colunas: linha de cima = mandinhos, linha de baixo = item de cada um.
	_grade = GridContainer.new()
	_grade.columns = GameState.MAX_MANDINHOS + 1   # +1: coluna dos textos à esquerda
	_grade.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grade.add_theme_constant_override("h_separation", 24)
	_grade.add_theme_constant_override("v_separation", 6)
	vbox.add_child(_grade)

	_descricao = Label.new()
	_descricao.custom_minimum_size = Vector2(180, 0)
	_descricao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_descricao.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_descricao.add_theme_font_size_override("font_size", 9)
	vbox.add_child(_descricao)

	visibility_changed.connect(_ao_mudar_visibilidade)
	atualizar()

func _exit_tree() -> void:
	_fechar_mini_hud()

func _ao_mudar_visibilidade() -> void:
	if visible:
		atualizar()
	else:
		_fechar_mini_hud()

func atualizar() -> void:
	if _grade == null:
		return
	_fechar_mini_hud()
	_mostrar_descricao("")
	for filho in _grade.get_children():
		_grade.remove_child(filho)
		filho.queue_free()

	_grade.add_child(_criar_rotulo("Mandinhos"))
	for i in GameState.MAX_MANDINHOS:
		_grade.add_child(_criar_slot_mandinho(i))
	_grade.add_child(_criar_rotulo("Item"))
	for i in GameState.MAX_MANDINHOS:
		_grade.add_child(_criar_slot_item(i))

func _criar_rotulo(texto: String) -> Label:
	var l := Label.new()
	l.text = GameState.texto_sem_acentos(texto)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", PAL_CREME)
	l.add_theme_font_size_override("font_size", 10)
	return l

# ---------------------------- slots ----------------------------

func _novo_slot(ocupado: bool) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = TAM_SLOT
	if ocupado:
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.add_theme_stylebox_override("panel", _estilo(PAL_ROXO_ESC, PAL_ROXO_MED, 6, 2))
	else:
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", _estilo(COR_SLOT_VAZIO, PAL_ROXO_MED, 6, 1))
	return p

func _adicionar_icone(slot: Panel, textura: Texture2D) -> void:
	var icone := TextureRect.new()
	icone.texture = textura
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icone.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	slot.add_child(icone)

func _ligar_hover(slot: Panel, texto: String) -> void:
	slot.mouse_entered.connect(func():
		slot.add_theme_stylebox_override("panel", _estilo(PAL_ROXO_MED, PAL_DOURADO, 6, 2))
		_mostrar_descricao(texto))
	slot.mouse_exited.connect(func():
		slot.add_theme_stylebox_override("panel", _estilo(PAL_ROXO_ESC, PAL_ROXO_MED, 6, 2))
		_mostrar_descricao(""))

func _criar_slot_mandinho(indice: int) -> Panel:
	if indice >= GameState.mandinhos.size():
		return _novo_slot(false)
	var m := GameState.mandinhos[indice]
	var slot := _novo_slot(true)
	slot.custom_minimum_size = TAM_SLOT_MANDINHO
	var linha := HBoxContainer.new()
	linha.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	linha.add_theme_constant_override("separation", 2)
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(linha)
	_adicionar_icone_linha(linha, m.get_icone())
	var ataque: AttackBase = m.basic_attack
	_adicionar_icone_linha(linha, ataque.get_icon() if ataque != null else null)
	slot.mouse_default_cursor_shape = Control.CURSOR_HELP
	_ligar_hover(slot, _resumo_mandinho_com_ataque(m))
	return slot

func _adicionar_icone_linha(linha: HBoxContainer, textura: Texture2D) -> void:
	var icone := TextureRect.new()
	icone.custom_minimum_size = Vector2(32, 32)
	icone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icone.texture = textura
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icone.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	linha.add_child(icone)

func _resumo_mandinho_com_ataque(mandinho: CreatureResource) -> String:
	var resumo := mandinho.get_resumo()
	var ataque: AttackBase = mandinho.basic_attack
	if ataque == null:
		return GameState.texto_sem_acentos("%s\nHABILIDADE: NENHUMA EQUIPADA" % resumo)

	var base_dano: Variant = ataque.get("damage")
	var dano_texto := "--"
	if base_dano is int or base_dano is float:
		var dano_final := roundi(float(base_dano) + float(maxi(mandinho.creature_attack, 0)) * ataque.strength_scaling)
		dano_texto = str(maxi(dano_final, 0))
	var cooldown_final := GameState.cooldown_ataque_com_modificadores(mandinho, ataque.cooldown)
	var cooldown_texto := "%.2f S" % cooldown_final
	var alcance_texto := "LONGO (RANGED)"
	if ataque is MeleeBaseAttack or ataque is DashAttackBase or ataque is CircularBlastAttack:
		alcance_texto = "CURTO (MELEE)"
	var descricao := ataque.get_description()
	if descricao.is_empty():
		descricao = "SEM DESCRICAO DISPONIVEL"
	return GameState.texto_sem_acentos("%s\nHABILIDADE: %s\nDANO: %s  COOLDOWN: %s\nALCANCE: %s\n%s" % [
		resumo,
		ataque.get_attack_name(),
		dano_texto,
		cooldown_texto,
		alcance_texto,
		descricao
	])

func _criar_slot_item(indice: int) -> Panel:
	# Sem mandinho nesta posição, não há onde equipar item.
	if indice >= GameState.mandinhos.size():
		return _novo_slot(false)
	var slot := _novo_slot(true)
	slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var item := GameState.itens_equipados[indice]
	if item != null:
		_adicionar_icone(slot, item.card_art)
		_ligar_hover(slot, GameState.texto_sem_acentos("%s\n%s" % [item.card_name, item.card_description]))
	else:
		_ligar_hover(slot, "Clique para equipar um item")
	slot.gui_input.connect(func(evento: InputEvent):
		if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
			_abrir_mini_hud(indice, slot))
	return slot

# ---------------------------- mini HUD ----------------------------

func _abrir_mini_hud(indice: int, slot: Control) -> void:
	# Clicar de novo no mesmo slot apenas fecha o mini HUD.
	var fechar_apenas := _mini_hud != null and _mini_indice == indice
	_fechar_mini_hud()
	if fechar_apenas:
		return

	_mini_indice = indice
	_mini_hud = PanelContainer.new()
	_mini_hud.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mini_hud.add_theme_stylebox_override("panel", _estilo(Color(PAL_ESCURO, 0.98), PAL_DOURADO, 8, 2, 8))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_mini_hud.add_child(vbox)

	var titulo := Label.new()
	titulo.text = "ESCOLHA UM ITEM"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_color_override("font_color", PAL_CREME)
	titulo.add_theme_font_size_override("font_size", 10)
	vbox.add_child(titulo)

	if GameState.inventario_itens.is_empty():
		var vazio := Label.new()
		vazio.text = "VOCE NAO TEM ITENS."
		vazio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vazio.add_theme_color_override("font_color", PAL_LILAS)
		vazio.add_theme_font_size_override("font_size", 9)
		vbox.add_child(vazio)
	else:
		var grade := GridContainer.new()
		grade.columns = COLUNAS_MINI
		grade.add_theme_constant_override("h_separation", 4)
		grade.add_theme_constant_override("v_separation", 4)
		vbox.add_child(grade)
		for item in GameState.inventario_itens:
			grade.add_child(_criar_botao_item_mini(indice, item))

	if GameState.itens_equipados[indice] != null:
		var remover := Button.new()
		remover.text = "REMOVER ITEM"
		remover.add_theme_font_size_override("font_size", 9)
		_estilizar_botao_mini(remover)
		remover.pressed.connect(func():
			GameState.desequipar_item(indice)
			atualizar())
		vbox.add_child(remover)

	# Fica no mesmo CanvasLayer do painel (fora do container) e abaixo do slot clicado.
	var pai := get_parent()
	if pai == null:
		_mini_hud.queue_free()
		_mini_hud = null
		return
	pai.add_child(_mini_hud)
	_mini_hud.position = slot.global_position + Vector2(0, slot.size.y + 4)

func _criar_botao_item_mini(indice: int, item: CardResource) -> Button:
	var b := Button.new()
	b.custom_minimum_size = TAM_ITEM_MINI
	b.icon = item.card_art
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", int(TAM_ITEM_MINI.x) - 12)
	b.tooltip_text = GameState.texto_sem_acentos("%s\n%s" % [item.card_name, item.card_description])
	_estilizar_botao_mini(b)
	b.pressed.connect(func():
		GameState.equipar_item(indice, item)
		atualizar())
	return b

func _estilizar_botao_mini(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _estilo(PAL_ROXO_ESC, PAL_ROXO_MED, 6, 2, 6))
	b.add_theme_stylebox_override("hover", _estilo(PAL_ROXO_MED, PAL_DOURADO, 6, 2, 6))
	b.add_theme_stylebox_override("pressed", _estilo(PAL_ESCURO, PAL_DOURADO, 6, 2, 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", PAL_CREME)
	b.add_theme_color_override("font_hover_color", PAL_CREME)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _fechar_mini_hud() -> void:
	if _mini_hud != null and is_instance_valid(_mini_hud):
		_mini_hud.queue_free()
	_mini_hud = null
	_mini_indice = -1

# ---------------------------- descrição ----------------------------

func _mostrar_descricao(texto: String) -> void:
	if _descricao == null:
		return
	if texto == "":
		_descricao.text = TEXTO_PADRAO
		_descricao.add_theme_color_override("font_color", PAL_LILAS)
	else:
		_descricao.text = GameState.texto_sem_acentos(texto)
		_descricao.add_theme_color_override("font_color", PAL_CREME)
