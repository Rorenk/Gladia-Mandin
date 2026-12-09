extends CanvasLayer
class_name DescarteMandinhoUI
## Diálogo da loja: o jogador já tem o máximo de mandinhos e precisa escolher
## qual descartar para comprar o novo, ou cancelar a compra.

signal escolhido(indice: int)
signal cancelado

const PAL_ESCURO    := Color("#110b28")
const PAL_ROXO_ESC  := Color("#3c2c43")
const PAL_ROXO_MED  := Color("#5f446b")
const PAL_LILAS     := Color("#9a7ba9")
const PAL_CREME     := Color("#fddfb6")
const PAL_DOURADO   := Color("#ffc944")

func _estilo(cor: Color, borda: Color, raio: int, esp_borda: int, margem: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.border_color = borda
	s.set_corner_radius_all(raio)
	s.set_border_width_all(esp_borda)
	if margem > 0:
		s.set_content_margin_all(margem)
	return s

func _estilizar_botao(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _estilo(PAL_ROXO_ESC, PAL_ROXO_MED, 6, 2, 8))
	b.add_theme_stylebox_override("hover", _estilo(PAL_ROXO_MED, PAL_DOURADO, 6, 2, 8))
	b.add_theme_stylebox_override("pressed", _estilo(PAL_ESCURO, PAL_DOURADO, 6, 2, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", PAL_CREME)
	b.add_theme_color_override("font_hover_color", PAL_CREME)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _novo_label(texto: String, cor: Color, tamanho: int, largura: float = 0.0) -> Label:
	var l := Label.new()
	l.text = GameState.texto_sem_acentos(texto)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", cor)
	l.add_theme_font_size_override("font_size", roundi(tamanho * 0.85))
	if largura > 0.0:
		l.custom_minimum_size = Vector2(largura, 0)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

## Monta o diálogo para a compra desta carta.
func abrir(card: CardResource) -> void:
	layer = 60

	# Fundo escuro que também bloqueia cliques nas cartas da loja.
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.6)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fundo)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centro)

	var painel := PanelContainer.new()
	painel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	painel.add_theme_stylebox_override("panel", _estilo(Color(PAL_ESCURO, 0.98), PAL_LILAS, 10, 2, 14))
	centro.add_child(painel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	painel.add_child(vbox)

	vbox.add_child(_novo_label("Limite de mandinhos", PAL_CREME, 16))
	vbox.add_child(_novo_label(
		"Voce ja tem %d mandinhos. Para comprar %s por DINHEIRO %d, escolha um para descartar (sem reembolso) ou cancele a compra."
			% [GameState.MAX_MANDINHOS, GameState.texto_sem_acentos(card.card_name), card.card_price],
		PAL_LILAS, 12, 300.0))

	var opcoes := HBoxContainer.new()
	opcoes.alignment = BoxContainer.ALIGNMENT_CENTER
	opcoes.add_theme_constant_override("separation", 12)
	vbox.add_child(opcoes)

	for i in GameState.mandinhos.size():
		opcoes.add_child(_criar_opcao(i))

	var cancelar := Button.new()
	cancelar.text = "CANCELAR COMPRA"
	_estilizar_botao(cancelar)
	cancelar.pressed.connect(func(): cancelado.emit())
	vbox.add_child(cancelar)

func _criar_opcao(indice: int) -> Control:
	var m := GameState.mandinhos[indice]
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 4)

	var b := Button.new()
	b.text = GameState.texto_sem_acentos("Descartar\n%s" % m.creature_name)
	b.icon = m.get_icone()
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("icon_max_width", 40)
	b.custom_minimum_size = Vector2(130, 90)
	_estilizar_botao(b)
	b.pressed.connect(func(): escolhido.emit(indice))
	coluna.add_child(b)

	var detalhes := "HP %d  ATQ %d  DEF %d  VEL %d" % [m.creature_max_hp, m.creature_attack, m.creature_defense, m.creature_speed]
	var item := GameState.itens_equipados[indice]
	if item != null:
		detalhes += "\nItem: %s (volta ao inventario)" % GameState.texto_sem_acentos(item.card_name)
	coluna.add_child(_novo_label(detalhes, PAL_LILAS, 10, 130.0))
	return coluna

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancelado.emit()
