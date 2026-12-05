extends Node2D

const CENA_LOJA := "res://scenes/loja_scenes/loja_mandinhos.tscn"
const CENA_BATALHA := "res://scenes/battle.tscn"
@export var quarto := Rect2(0, 0, 640, 360)
@export var escala_longe := 2.0
@export var escala_perto := 2.0
@export var intensidade_squash := 0.15
@export var velocidade_squash := 8.0
@export var intensidade_achatamento := 0.3
@export var velocidade_transicao_escala := 12.0
@onready var cam: Camera2D = $Camera2D
@onready var criatura: CreatureBattleTemplate = $CreaturePlayerUm   # mandinho em foco (arrastado/treinando)
@onready var botao_loja: BaseButton = $UI/Barra/BotaoLoja
@onready var botao_inventario: BaseButton = $UI/Barra/BotaoInventario
@onready var inventario: InventarioUI = $UI/PanelInventory
@onready var inventario_itens: InventarioItensUI = $UI/PanelInventoryItens
@onready var botao_inventario_mandinhos: BaseButton = $UI/Barra/BotaoInventarioMandinhos
@onready var inventario_mandinhos: InventarioMandinhosUI = $UI/PanelInventoryMandinhos

var painel_treino: TrainingPanel
var radar_chart: CreatureRadarChart
var criatura_hovered: CreatureBattleTemplate
var preso_no_slot: SlotMobilia = null
var criaturas: Array[CreatureBattleTemplate] = []
var _dados_originais := {}   # criatura em cena -> CreatureResource no GameState
var _tempo_animacao := {}    # criatura em cena -> fase do squash
var arrastando := false
var _arrastando_mobilia := false
var label_dias: Label
var resumo: ResumoTreinoPanel
var confirmacao_batalha: ConfirmacaoBatalhaPanel

func _ready() -> void:
	_criar_mandinhos()
	_criar_radar_chart()

	_ajustar_camera()
	get_viewport().size_changed.connect(_ajustar_camera)

	botao_loja.pressed.connect(_abrir_loja)
	botao_inventario.pressed.connect(_alternar_inventario)
	inventario.hide()
	inventario_itens.hide()
	botao_inventario_mandinhos.pressed.connect(_alternar_inventario_mandinhos)
	inventario_mandinhos.hide()
	inventario.arrasto_iniciado.connect(_ao_iniciar_arrasto_mobilia)
	inventario.arrasto_terminado.connect(_ao_soltar_mobilia)
	inventario.visibility_changed.connect(_atualizar_guias)

	painel_treino = TrainingPanel.new()
	$UI.add_child(painel_treino)
	painel_treino.confirmado.connect(_ao_confirmar_treino)
	painel_treino.cancelado.connect(_ao_cancelar_treino)
	_criar_hud_dias()
	resumo = ResumoTreinoPanel.new()
	$UI.add_child(resumo)
	resumo.continuar.connect(_ir_para_batalha)
	# Adicionado por último para ficar por cima dos outros painéis.
	confirmacao_batalha = ConfirmacaoBatalhaPanel.new()
	$UI.add_child(confirmacao_batalha)
	confirmacao_batalha.confirmado.connect(_ir_para_batalha)

# Um mandinho em cena para cada mandinho possuído.
func _criar_mandinhos() -> void:
	var lista: Array[CreatureResource] = GameState.mandinhos.duplicate()
	if lista.is_empty():
		lista.append(GameState.creature_escolhida)
	criaturas = [criatura]
	# Duplica antes de carregar os dados, para a cópia não herdar sinais conectados.
	for i in range(1, lista.size()):
		var copia := criatura.duplicate() as CreatureBattleTemplate
		copia.name = "CreaturePlayer%d" % (i + 1)
		copia.position = criatura.position + Vector2(220.0 * i, 0)
		add_child(copia)
		for outra in criaturas:
			copia.add_collision_exception_with(outra)
			outra.add_collision_exception_with(copia)
		criaturas.append(copia)

	for i in criaturas.size():
		var c := criaturas[i]
		c._carregar_creature_data(lista[i].duplicate(true))
		c.stats_hovered.connect(_ao_pairar_mandinho)
		c.stats_hover_exited.connect(_ao_sair_mandinho)
		c.set_physics_process(false)
		if c.life_bar != null:
			c.life_bar.visible = false
		_dados_originais[c] = lista[i]
		_tempo_animacao[c] = randf() * TAU

func _criar_radar_chart() -> void:
	radar_chart = CreatureRadarChart.new()
	radar_chart.compact = false
	radar_chart.background_color = Color("#11101bdc")
	radar_chart.custom_minimum_size = Vector2(110.24, 110.24)
	$UI.add_child(radar_chart)
	$UI.move_child(radar_chart, 0)
	radar_chart.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	radar_chart.offset_left = 8.0
	radar_chart.offset_top = -118.24
	radar_chart.offset_right = 118.24
	radar_chart.offset_bottom = -8.0
	radar_chart.set_creature(criatura.creature_dados)
	radar_chart.hide()

func _ao_pairar_mandinho(mandinho: CreatureBattleTemplate) -> void:
	criatura_hovered = mandinho
	radar_chart.set_creature(mandinho.creature_dados)
	radar_chart.show()

func _ao_sair_mandinho(mandinho: CreatureBattleTemplate) -> void:
	if criatura_hovered != mandinho:
		return
	criatura_hovered = null
	radar_chart.hide()

func _ajustar_camera() -> void:
	var tela := get_viewport_rect().size
	var z := minf(tela.x / quarto.size.x, tela.y / quarto.size.y)
	cam.zoom = Vector2(z, z)
	cam.position = quarto.get_center()

func _abrir_loja() -> void:
	get_tree().change_scene_to_file(CENA_LOJA)

func _alternar_inventario_mandinhos() -> void:
	inventario_mandinhos.visible = not inventario_mandinhos.visible
	if inventario_mandinhos.visible:
		_fechar_outros_paineis(inventario_mandinhos)

func _alternar_inventario() -> void:
	inventario.visible = not inventario.visible
	if inventario.visible:
		_fechar_outros_paineis(inventario)
	else:
		for slot in _slots():
			slot.limpar_destaque()

# Só um painel de inventário fica aberto por vez (todos aparecem no mesmo lugar).
func _fechar_outros_paineis(manter: Control) -> void:
	if manter != inventario and inventario.visible:
		inventario.hide()
		for slot in _slots():
			slot.limpar_destaque()
	if manter != inventario_itens:
		inventario_itens.hide()
	if manter != inventario_mandinhos:
		inventario_mandinhos.hide()

# TAB faz o mesmo que clicar no botão do inventário de mandinhos.
# Usa _input para a UI não consumir o TAB na navegação de foco.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB):
		return
	get_viewport().set_input_as_handled()
	# Com a confirmação de batalha aberta o botão fica bloqueado; o TAB também.
	if not confirmacao_batalha.visible:
		_alternar_inventario_mandinhos()

func _unhandled_input(event: InputEvent) -> void:
	if preso_no_slot != null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		# pode_andar fica false no mandinho que está sob o mouse.
		for c in criaturas:
			if not c.pode_andar:
				criatura = c
				radar_chart.set_creature(c.creature_dados)
				arrastando = true
				criatura.set_meta("sendo_arrastado", true)
				break

func _soltar() -> void:
	arrastando = false
	criatura.set_meta("sendo_arrastado", false)
	_checar_treino()


func _physics_process(delta: float) -> void:
	if arrastando and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_soltar()

	for c in criaturas:
		if c == criatura and preso_no_slot != null:
			_manter_preso(delta)
		elif c == criatura and arrastando:
			_arrastar_criatura(delta)
		else:
			_mover_criatura(c, delta)

func _arrastar_criatura(delta: float) -> void:
	var destino := get_global_mouse_position().clamp(quarto.position, quarto.end)
	criatura.global_position = destino
	criatura.velocity = Vector2.ZERO

	_tempo_animacao[criatura] += delta * velocidade_squash
	var onda := sin(_tempo_animacao[criatura])
	var escala_achatada := Vector2(
		_escala_atual(criatura) * (1.0 + intensidade_achatamento + onda * intensidade_squash),
		_escala_atual(criatura) * (1.0 - intensidade_achatamento - onda * intensidade_squash)
	)
	criatura.scale = criatura.scale.lerp(escala_achatada, clampf(delta * velocidade_transicao_escala, 0.0, 1.0))

func _mover_criatura(c: CreatureBattleTemplate, delta: float) -> void:
	if not c.pode_andar:
		c.scale = c.scale.lerp(Vector2.ONE * _escala_atual(c), clampf(delta * velocidade_transicao_escala, 0.0, 1.0))
		return

	c.velocity = c.direcao * c.creature_dados.creature_speed

	if c.direcao.x < 0:
		c.sprite.flip_h = true
	elif c.direcao.x > 0:
		c.sprite.flip_h = false

	_tempo_animacao[c] += delta * velocidade_squash
	var onda := sin(_tempo_animacao[c])
	var escala_squash := Vector2(
		_escala_atual(c) * (1.0 + onda * intensidade_squash),
		_escala_atual(c) * (1.0 - onda * intensidade_squash)
	)
	c.scale = c.scale.lerp(escala_squash, clampf(delta * velocidade_transicao_escala, 0.0, 1.0))

	c.trocar_direcao_timer -= delta
	if c.trocar_direcao_timer <= 0:
		c._sortear_nova_direcao()

	c.move_and_slide()
	_checar_paredes(c)

func _checar_paredes(c: CreatureBattleTemplate) -> void:
	for i in c.get_slide_collision_count():
		var colisao := c.get_slide_collision(i)
		var objeto := colisao.get_collider() as Node
		if objeto != null and objeto.is_in_group("limite"):
			c.direcao = (quarto.get_center() - c.global_position).normalized()
			break

func _escala_atual(c: CreatureBattleTemplate) -> float:
	var t := clampf(inverse_lerp(quarto.position.y, quarto.end.y, c.global_position.y), 0.0, 1.0)
	return c.escala_base * lerpf(escala_longe, escala_perto, t)

func _slots() -> Array[SlotMobilia]:
	var lista: Array[SlotMobilia] = []
	for n in get_tree().get_nodes_in_group("slots_mobilia"):
		lista.append(n as SlotMobilia)
	return lista

func _ao_iniciar_arrasto_mobilia(m: mobiliaRS) -> void:
	_arrastando_mobilia = true
	inventario.hide()
	for slot in _slots():
		slot.destacar(m)
	_atualizar_guias()

func _ao_soltar_mobilia(m: mobiliaRS) -> void:
	_arrastando_mobilia = false
	for slot in _slots():
		slot.limpar_destaque()

	var ponto := get_global_mouse_position()
	for slot in _slots():
		if slot.contem_ponto(ponto) and slot.colocar(m):
			break

	inventario.show()
	_atualizar_guias()

func _atualizar_guias() -> void:
	var mostrar := inventario.visible or _arrastando_mobilia
	for slot in _slots():
		slot.mostrar_guia(mostrar)

func _nome_criatura() -> String:
	var n = criatura.creature_dados.get("creature_name")
	return str(n) if n != null else "o mandinho"

func _area_slot_tela(slot: SlotMobilia) -> Rect2:
	var r := Rect2(slot.global_position + Vector2(-slot.tamanho.x / 2.0, 0), slot.tamanho)
	var ct := get_viewport().get_canvas_transform()
	var p0 := ct * r.position
	var p1 := ct * r.end
	return Rect2(p0, p1 - p0)

func _manter_preso(delta: float) -> void:
	criatura.global_position = _ponto_de_treino(preso_no_slot)
	criatura.velocity = Vector2.ZERO
	criatura.scale = criatura.scale.lerp(Vector2.ONE * _escala_atual(criatura), clampf(delta * velocidade_transicao_escala, 0.0, 1.0))

func _ponto_de_treino(slot: SlotMobilia) -> Vector2:
	return slot.global_position + Vector2(0, slot.tamanho.y / 2.0)

func _checar_treino() -> void:
	if GameState.dias_restantes <= 0:
		return
	for slot in _slots():
		var atributo := slot.atributo_treino()
		if atributo != "" and slot.contem_ponto(criatura.global_position):
			preso_no_slot = slot
			criatura.global_position = _ponto_de_treino(slot)
			criatura.velocity = Vector2.ZERO
			painel_treino.abrir(slot, _nome_criatura(), atributo, _area_slot_tela(slot))
			return

func _ao_confirmar_treino(slot: SlotMobilia, atributo: String) -> void:
	var r = GameState.treinar(atributo, slot.mobilia, criatura.creature_dados, _dados_originais[criatura])
	if r.is_empty():
		return
	criatura_hovered = null
	radar_chart.set_creature(criatura.creature_dados)
	_atualizar_dias()

	var pct := int(round(r["bonus"] * 100.0))
	var texto := "Treino %s! %s +%d%% (%s → %s)" % [r["qualidade"], atributo, pct, _fmt(r["antes"]), _fmt(r["depois"])]
	if GameState.dias_restantes <= 0:
		texto += "\nOs dias acabaram!"
		#get_tree().change_scene_to_file("res://scenes/battle.tscn")
	painel_treino.mostrar_resultado(texto, GameState.dias_restantes)

func _ao_cancelar_treino() -> void:
	preso_no_slot = null
	if GameState.dias_restantes <= 0:
		_mostrar_resumo()

func _mostrar_resumo() -> void:
	var itens: Array = []
	for atributo in GameState.ciclo:
		var reg: Dictionary = GameState.ciclo[atributo]
		var ganho = reg["depois"] - reg["antes"]
		var n: int = reg["treinos"]
		var txt := "%s → %s (+%s)  ·  %d %s" % [_fmt(reg["antes"]), _fmt(reg["depois"]), _fmt(ganho), n, "treino" if n == 1 else "treinos"]
		itens.append([atributo, txt])
	resumo.mostrar(itens)

func _ir_para_batalha() -> void:
	GameState.novo_ciclo()
	if GameState.campanha_ativa:
		GameState.abrir_mapa_campanha("battle")
	else:
		get_tree().change_scene_to_file(CENA_BATALHA)

func _atualizar_dias() -> void:
	label_dias.text = "Dias: %d" % GameState.dias_restantes

func _fmt(v) -> String:
	return str(v) if v is int else str(snappedf(v, 0.1))

func _criar_hud_dias() -> void:
	var caixa := PanelContainer.new()
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color("#110b28", 0.9)
	estilo.border_color = Color("#9a7ba9")
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(6)
	estilo.set_content_margin_all(6)
	caixa.add_theme_stylebox_override("panel", estilo)

	label_dias = Label.new()
	label_dias.add_theme_color_override("font_color", Color("#ffc944"))
	caixa.add_child(label_dias)

	# Coluna no canto superior direito: "Dias" em cima, botão de batalha embaixo.
	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_theme_constant_override("separation", 6)
	coluna.add_child(caixa)

	var botao_batalha := ConfirmacaoBatalhaPanel.criar_botao("Batalha")
	botao_batalha.pressed.connect(func() -> void: confirmacao_batalha.abrir())
	coluna.add_child(botao_batalha)

	$UI.add_child(coluna)
	coluna.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	coluna.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_atualizar_dias()
