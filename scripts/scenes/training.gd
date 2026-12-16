extends Node2D

const CENA_LOJA := "res://scenes/loja_scenes/loja_mandinhos.tscn"
const CENA_BATALHA := "res://scenes/battle.tscn"
const FONTE_EVOLUCAO: Font = preload("res://assets/sprites/effects/fonteff.png")
const SHADER_EVOLUCAO: Shader = preload("res://scripts/ui/evolution_screen.gdshader")
const SHADER_SPOTLIGHT_TUTORIAL: Shader = preload("res://scripts/ui/tutorial_spotlight_mask.gdshader")
const CENA_EVOLUCAO: PackedScene = preload("res://scenes/evolution_screen.tscn")
@export var quarto := Rect2(0, 0, 640, 360)
@export var area_piso := Rect2(0, 146, 640, 214)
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
var slots_atividade: Dictionary = {}
var criaturas: Array[CreatureBattleTemplate] = []
var _dados_originais := {}   # criatura em cena -> CreatureResource no GameState
var _tempo_animacao := {}    # criatura em cena -> fase do squash
var _retornando_para_area: Dictionary = {}
var arrastando := false
var _arrastando_mobilia := false
var _mobilia_em_arrasto: mobiliaRS = null
var _slot_mobilia_pressionado: SlotMobilia = null
var _arrastando_mobilia_da_casa := false
var _inicio_arrasto_mobilia := Vector2.ZERO
var label_dias: Label
var tooltip_atividade: Label
var resumo: ResumoTreinoPanel
var botao_passar_dia: Button
var _tutorial_casa_ativo := false
var _tutorial_colocacao_movel := false
var _tutorial_casa_passo := 0
var _tutorial_casa_mensagem := 0
var _tutorial_casa_passos: Array[Dictionary] = []
var _tutorial_spotlight_layer: CanvasLayer
var _tutorial_spotlight_mask: ColorRect
var _tutorial_spotlight_material: ShaderMaterial
var _tutorial_botao_avancar: Button
var _tutorial_mensagem: Label
var _tutorial_foco_inicializado := false
var _tutorial_foco_centro := Vector2.ZERO
var _tutorial_foco_tamanho := Vector2.ZERO
var _tutorial_foco_alvo_centro := Vector2.ZERO
var _tutorial_foco_alvo_tamanho := Vector2.ZERO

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
	_criar_tooltip_atividade()

	_criar_hud_dias()
	resumo = ResumoTreinoPanel.new()
	$UI.add_child(resumo)
	resumo.continuar.connect(_ir_para_batalha)
	_atualizar_guias()
	if GameState.tutorial_colocacao_movel_pendente and GameState.tutorial_primeiro_movel != null and GameState.inventario.has(GameState.tutorial_primeiro_movel) and not GameState.treinamento:
		_iniciar_tutorial_colocacao_movel()
	elif GameState.tutorial_casa_pendente and not GameState.treinamento:
		_iniciar_tutorial_casa()
	# Adicionado por último para ficar por cima dos outros painéis.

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
		c._carregar_creature_data(GameState.aplicar_bonus_mobilias(lista[i]))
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
	radar_chart.custom_minimum_size = Vector2(140.0, 140.0)
	$UI.add_child(radar_chart)
	$UI.move_child(radar_chart, 0)
	radar_chart.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	radar_chart.offset_left = 8.0
	radar_chart.offset_top = -148.0
	radar_chart.offset_right = 148.0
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
	_atualizar_guias()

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
	_atualizar_guias()

# TAB faz o mesmo que clicar no botão do inventário de mandinhos.
# Usa _input para a UI não consumir o TAB na navegação de foco.
func fechar_interface_com_escape() -> bool:
	# ESC fecha primeiro o painel aberto; o menu global so aparece num segundo ESC.
	if inventario.visible:
		inventario.hide()
		for slot in _slots():
			slot.limpar_destaque()
	elif inventario_itens.visible:
		inventario_itens.hide()
	elif inventario_mandinhos.visible:
		inventario_mandinhos.hide()
	else:
		return false
	_atualizar_guias()
	return true

func _input(event: InputEvent) -> void:
	if _tutorial_casa_ativo:
		if event is InputEventKey:
			get_viewport().set_input_as_handled()
		elif _tutorial_colocacao_movel and event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
			if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_processar_clique_tutorial_movel()
		return
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB):
		return
	get_viewport().set_input_as_handled()
	# O inventário de criaturas continua acessível pelo TAB.
	_alternar_inventario_mandinhos()

func _unhandled_input(event: InputEvent) -> void:
	if _tutorial_casa_ativo:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and inventario.visible:
		for slot in _slots():
			if slot.mobilia != null and slot.contem_ponto(get_global_mouse_position()):
				_slot_mobilia_pressionado = slot
				_inicio_arrasto_mobilia = get_global_mouse_position()
				get_viewport().set_input_as_handled()
				return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		# pode_andar fica false no mandinho que está sob o mouse.
		for c in criaturas:
			if not c.pode_andar:
				criatura = c
				var indice := criaturas.find(c)
				GameState.atividades_do_dia.erase(indice)
				slots_atividade.erase(c)
				_atualizar_guias()
				radar_chart.set_creature(c.creature_dados)
				arrastando = true
				criatura.set_meta("sendo_arrastado", true)
				_atualizar_guias()
				queue_redraw()
				break

func _soltar() -> void:
	arrastando = false
	criatura.set_meta("sendo_arrastado", false)
	var limites := _limites_movimento(criatura)
	if not limites.has_point(criatura.global_position):
		_retornando_para_area[criatura] = true
	else:
		_retornando_para_area.erase(criatura)
	_checar_treino()
	_atualizar_guias()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _tutorial_casa_ativo:
		return
	if arrastando and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_soltar()

	for c in criaturas:
		if slots_atividade.has(c) and not (c == criatura and arrastando):
			_manter_no_slot(c, slots_atividade[c], delta)
		elif c == criatura and arrastando:
			_arrastar_criatura(delta)
		else:
			_mover_criatura(c, delta)
	if arrastando:
		queue_redraw()

func _draw() -> void:
	if not arrastando or criatura == null:
		return
	var limites := _limites_movimento(criatura)
	if not limites.has_point(criatura.global_position):
		var posicao_local := to_local(criatura.global_position)
		draw_circle(posicao_local, 18.0, Color("#fd355c", 0.20))
		draw_arc(posicao_local, 16.0, 0.0, TAU, 24, Color("#fd355c", 0.78), 1.5, true)

func _process(_delta: float) -> void:
	if _tutorial_casa_ativo:
		_atualizar_spotlight_casa(_delta)
	_atualizar_arrasto_mobilia_da_casa()
	_atualizar_tooltip_atividade()

func _iniciar_tutorial_casa() -> void:
	_tutorial_casa_passos = [
		{
			"alvo": botao_loja,
			"forma": "circle",
			"textos": [
				"AQUI FICA A LOJA! COMPRE NOVOS MANDINHOS E ITENS PARA FORTALECER SUA EQUIPE.",
				"VOCE PODE EQUIPAR ATE 2 ITENS. CONFIRA AS HABILIDADES DO MANDINHO PARA ESCOLHER ITENS QUE COMBINEM COM ELE.",
				"A LOJA TAMBEM VENDE MOVEIS. ELES AJUDAM SEUS MANDINHOS A RELAXAR E TREINAR, AUMENTANDO SEUS ATRIBUTOS."
			]
		},
		{
			"alvo": botao_inventario,
			"forma": "rounded",
			"textos": [
				"AQUI VOCE ORGANIZA E DECORA SUA CASA.",
				"ARRASTE OS MOVEIS PARA POSICIONA-LOS. VOCE PODE COLOCAR, REMOVER E REPOSICIONAR SUA MOBILIA.",
				"OS MOVEIS TAMBEM PERMITEM QUE SEUS MANDINHOS RELAXEM E TREINEM PARA AUMENTAR SEUS ATRIBUTOS."
			]
		},
		{
			"alvo": botao_inventario_mandinhos,
			"forma": "rounded",
			"textos": [
				"AQUI VOCE GERENCIA SEUS MANDINHOS.",
				"CONFIRA AS HABILIDADES DE CADA CRIATURA E EQUIPE OS ITENS QUE DESEJA USAR.",
				"ANALISE HABILIDADES E ATRIBUTOS PARA ESCOLHER EQUIPAMENTOS QUE COMBINEM COM CADA MANDINHO."
			]
		},
		{
			"alvo": get_node("Trabalhar") as SlotMobilia,
			"forma": "rounded",
			"textos": [
				"AQUI VOCE ENVIA SEUS MANDINHOS PARA TRABALHAR.",
				"ESCOLHA 1 OU 2 MANDINHOS PARA ACOMPANHA-LO E GANHAR DINHEIRO.",
				"CADA MANDINHO RENDE 50 MOEDAS POR DIA. COM 2 TRABALHANDO, VOCE GANHA 100."
			]
		},
		{
			"alvo": botao_passar_dia,
			"forma": "rounded",
			"textos": [
				"QUANDO TERMINAR DE ORGANIZAR A CASA E TREINAR, VOCE PODE PASSAR O DIA.",
				"O DIA AVANCA E SUAS ATIVIDADES DIARIAS SAO PROCESSADAS.",
				"PLANEJE SUAS ACOES ANTES DE AVANCAR PARA O PROXIMO DIA."
			]
		}
	]
	_tutorial_casa_ativo = true
	_tutorial_casa_passo = 0
	_tutorial_casa_mensagem = 0
	_criar_mascara_tutorial_casa()

func _iniciar_tutorial_colocacao_movel() -> void:
	var primeiro_alvo: SlotMobilia = _slot_valido_para_tutorial_movel()
	if primeiro_alvo == null or inventario.obter_slot_mobilia(GameState.tutorial_primeiro_movel) == null:
		return
	_tutorial_colocacao_movel = true
	_tutorial_casa_ativo = true
	_tutorial_casa_passo = 0
	_tutorial_casa_mensagem = 0
	_tutorial_casa_passos = [
		{
			"alvo": botao_inventario,
			"forma": "rounded",
			"textos": ["ABRA O MENU DE MOVEIS PARA ENCONTRAR O HALTER QUE VOCE RECEBEU."]
		},
		{
			"alvo": inventario.obter_slot_mobilia(GameState.tutorial_primeiro_movel),
			"forma": "rounded",
			"textos": ["SELECIONE O HALTER QUE VOCE RECEBEU. CLIQUE NELE PARA COMECAR A ARRASTAR."]
		},
		{
			"alvo": primeiro_alvo,
			"forma": "rounded",
			"textos": ["SOLTE O MOVEL EM UM QUADRADO LIVRE DA CASA PARA POSICIONA-LO."]
		}
	]
	_criar_mascara_tutorial_casa()

func _criar_mascara_tutorial_casa() -> void:
	_tutorial_spotlight_layer = CanvasLayer.new()
	_tutorial_spotlight_layer.name = "TutorialCasaSpotlight"
	_tutorial_spotlight_layer.layer = 40
	add_child(_tutorial_spotlight_layer)
	_tutorial_spotlight_mask = ColorRect.new()
	_tutorial_spotlight_mask.name = "SpotlightMask"
	_tutorial_spotlight_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tutorial_spotlight_mask.mouse_filter = Control.MOUSE_FILTER_STOP
	_tutorial_spotlight_material = ShaderMaterial.new()
	_tutorial_spotlight_material.shader = SHADER_SPOTLIGHT_TUTORIAL
	_tutorial_spotlight_material.set_shader_parameter("dim_alpha", 0.68)
	_tutorial_spotlight_mask.material = _tutorial_spotlight_material
	_tutorial_spotlight_layer.add_child(_tutorial_spotlight_mask)
	_criar_dialogo_tutorial_casa()
	_atualizar_dialogo_tutorial_casa()
	_atualizar_spotlight_casa(1.0)

func _slot_valido_para_tutorial_movel() -> SlotMobilia:
	var movel: mobiliaRS = GameState.tutorial_primeiro_movel
	for slot in _slots():
		if slot.aceita(movel):
			return slot
	return null

func _processar_clique_tutorial_movel() -> void:
	if _tutorial_casa_passo < 0 or _tutorial_casa_passo >= _tutorial_casa_passos.size():
		return
	var passo: Dictionary = _tutorial_casa_passos[_tutorial_casa_passo]
	var alvo := passo.get("alvo") as CanvasItem
	if not is_instance_valid(alvo) or not _retangulo_tela_tutorial(alvo).has_point(get_viewport().get_mouse_position()):
		return
	if _tutorial_casa_passo == 0:
		if not inventario.visible:
			_alternar_inventario()
		var item_slot := inventario.obter_slot_mobilia(GameState.tutorial_primeiro_movel)
		if item_slot == null:
			return
		_tutorial_casa_passos[1]["alvo"] = item_slot
		_tutorial_casa_passo = 1
		_atualizar_dialogo_tutorial_casa()
		_atualizar_spotlight_casa(1.0)
	elif _tutorial_casa_passo == 1:
		if inventario.iniciar_arrasto_tutorial(GameState.tutorial_primeiro_movel):
			var slot_destino := _slot_valido_para_tutorial_movel()
			if slot_destino != null:
				_tutorial_casa_passos[2]["alvo"] = slot_destino
				_tutorial_casa_passo = 2
				_atualizar_dialogo_tutorial_casa()
				_atualizar_spotlight_casa(1.0)

func _criar_dialogo_tutorial_casa() -> void:
	var caixa := PanelContainer.new()
	caixa.name = "DialogoTutorialCasa"
	caixa.anchor_left = 0.025
	caixa.anchor_top = 0.81
	caixa.anchor_right = 0.975
	caixa.anchor_bottom = 0.975
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color("#110b28")
	estilo.border_color = Color("#9a7ba9")
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(7)
	estilo.set_content_margin_all(8.0)
	caixa.add_theme_stylebox_override("panel", estilo)
	_tutorial_spotlight_layer.add_child(caixa)

	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 4)
	caixa.add_child(coluna)
	_tutorial_mensagem = Label.new()
	_tutorial_mensagem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_mensagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tutorial_mensagem.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tutorial_mensagem.add_theme_font_override("font", FONTE_EVOLUCAO)
	_tutorial_mensagem.add_theme_font_size_override("font_size", 8)
	_tutorial_mensagem.add_theme_color_override("font_color", Color("#fddfb6"))
	coluna.add_child(_tutorial_mensagem)
	var rodape := HBoxContainer.new()
	rodape.alignment = BoxContainer.ALIGNMENT_END
	coluna.add_child(rodape)
	_tutorial_botao_avancar = Button.new()
	_tutorial_botao_avancar.text = GameState.texto_sem_acentos("CONTINUAR")
	_tutorial_botao_avancar.custom_minimum_size = Vector2(100.0, 25.0)
	_tutorial_botao_avancar.add_theme_font_override("font", FONTE_EVOLUCAO)
	_tutorial_botao_avancar.add_theme_font_size_override("font_size", 8)
	_tutorial_botao_avancar.add_theme_color_override("font_color", Color("#fddfb6"))
	_tutorial_botao_avancar.add_theme_stylebox_override("normal", _estilo_botao_tutorial_casa(Color("#3c2c43"), Color("#9a7ba9")))
	_tutorial_botao_avancar.add_theme_stylebox_override("hover", _estilo_botao_tutorial_casa(Color("#5f446b"), Color("#ffc944")))
	_tutorial_botao_avancar.pressed.connect(_avancar_tutorial_casa)
	rodape.add_child(_tutorial_botao_avancar)
	_tutorial_botao_avancar.visible = not _tutorial_colocacao_movel

func _atualizar_dialogo_tutorial_casa() -> void:
	if _tutorial_casa_passo < 0 or _tutorial_casa_passo >= _tutorial_casa_passos.size():
		return
	var passo: Dictionary = _tutorial_casa_passos[_tutorial_casa_passo]
	var textos: Array = passo["textos"]
	_tutorial_mensagem.text = GameState.texto_sem_acentos(str(textos[_tutorial_casa_mensagem]))
	var ultima_mensagem := _tutorial_casa_passo == _tutorial_casa_passos.size() - 1 and _tutorial_casa_mensagem == textos.size() - 1
	_tutorial_botao_avancar.visible = not _tutorial_colocacao_movel
	_tutorial_botao_avancar.text = GameState.texto_sem_acentos("CONCLUIR" if ultima_mensagem else "CONTINUAR")

func _avancar_tutorial_casa() -> void:
	if not _tutorial_casa_ativo or _tutorial_colocacao_movel:
		return
	var passo_atual: Dictionary = _tutorial_casa_passos[_tutorial_casa_passo]
	var textos: Array = passo_atual["textos"]
	if _tutorial_casa_mensagem < textos.size() - 1:
		_tutorial_casa_mensagem += 1
		_atualizar_dialogo_tutorial_casa()
		return
	if _tutorial_casa_passo < _tutorial_casa_passos.size() - 1:
		_tutorial_casa_passo += 1
		_tutorial_casa_mensagem = 0
		_atualizar_dialogo_tutorial_casa()
		return
	_tutorial_casa_ativo = false
	GameState.tutorial_casa_pendente = false
	_tutorial_spotlight_layer.queue_free()
	if GameState.tutorial_jornada_ativa and GameState.tutorial_primeiro_movel != null and GameState.inventario.has(GameState.tutorial_primeiro_movel):
		GameState.tutorial_colocacao_movel_pendente = true
		call_deferred("_iniciar_tutorial_colocacao_movel")

func _atualizar_spotlight_casa(delta: float) -> void:
	if _tutorial_casa_passos.is_empty() or not is_instance_valid(_tutorial_spotlight_material):
		return
	var passo: Dictionary = _tutorial_casa_passos[_tutorial_casa_passo]
	var alvo: CanvasItem = passo.get("alvo") as CanvasItem
	if not is_instance_valid(alvo):
		return
	var retangulo := _retangulo_tela_tutorial(alvo)
	var margem: float = float(passo.get("margem", 8.0))
	_tutorial_foco_alvo_centro = retangulo.get_center()
	_tutorial_foco_alvo_tamanho = retangulo.size * 0.5 + Vector2(margem, margem)
	if not _tutorial_foco_inicializado:
		_tutorial_foco_centro = _tutorial_foco_alvo_centro
		_tutorial_foco_tamanho = _tutorial_foco_alvo_tamanho
		_tutorial_foco_inicializado = true
	else:
		var suavizacao := 1.0 - exp(-delta * 12.0)
		_tutorial_foco_centro = _tutorial_foco_centro.lerp(_tutorial_foco_alvo_centro, suavizacao)
		_tutorial_foco_tamanho = _tutorial_foco_tamanho.lerp(_tutorial_foco_alvo_tamanho, suavizacao)
	var raio: float = minf(_tutorial_foco_tamanho.x, _tutorial_foco_tamanho.y)
	if str(passo.get("forma", "rounded")) == "circle":
		raio = maxf(_tutorial_foco_tamanho.x, _tutorial_foco_tamanho.y)
	else:
		raio = minf(raio, 8.0)
	_tutorial_spotlight_material.set_shader_parameter("screen_size", get_viewport_rect().size)
	_tutorial_spotlight_material.set_shader_parameter("focus_center", _tutorial_foco_centro)
	_tutorial_spotlight_material.set_shader_parameter("focus_half_size", _tutorial_foco_tamanho)
	_tutorial_spotlight_material.set_shader_parameter("corner_radius", raio)
	_tutorial_spotlight_material.set_shader_parameter("focus_circle", str(passo.get("forma", "rounded")) == "circle")

func _retangulo_tela_tutorial(alvo: CanvasItem) -> Rect2:
	var tamanho: Vector2
	var origem_local := Vector2.ZERO
	if alvo is Control:
		tamanho = (alvo as Control).size
	elif alvo is SlotMobilia:
		var slot := alvo as SlotMobilia
		tamanho = slot.tamanho
		origem_local = Vector2(-tamanho.x * 0.5, 0.0)
	else:
		return Rect2(alvo.get_global_transform_with_canvas().origin, Vector2.ZERO)
	var transformacao: Transform2D = alvo.get_global_transform_with_canvas()
	var ponto_a := transformacao * origem_local
	var ponto_b := transformacao * (origem_local + Vector2(tamanho.x, 0.0))
	var ponto_c := transformacao * (origem_local + Vector2(0.0, tamanho.y))
	var ponto_d := transformacao * (origem_local + tamanho)
	var esquerda := minf(minf(ponto_a.x, ponto_b.x), minf(ponto_c.x, ponto_d.x))
	var direita := maxf(maxf(ponto_a.x, ponto_b.x), maxf(ponto_c.x, ponto_d.x))
	var topo := minf(minf(ponto_a.y, ponto_b.y), minf(ponto_c.y, ponto_d.y))
	var baixo := maxf(maxf(ponto_a.y, ponto_b.y), maxf(ponto_c.y, ponto_d.y))
	return Rect2(Vector2(esquerda, topo), Vector2(direita - esquerda, baixo - topo))

func _estilo_botao_tutorial_casa(fundo: Color, borda: Color) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = fundo
	estilo.border_color = borda
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(5)
	return estilo

func _atualizar_arrasto_mobilia_da_casa() -> void:
	if _slot_mobilia_pressionado == null:
		return
	if not inventario.visible:
		_slot_mobilia_pressionado.cancelar_arrasto_da_casa()
		_slot_mobilia_pressionado = null
		_arrastando_mobilia_da_casa = false
		return
	var mouse_mundo := get_global_mouse_position()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		if not _arrastando_mobilia_da_casa and mouse_mundo.distance_to(_inicio_arrasto_mobilia) >= 8.0:
			_arrastando_mobilia_da_casa = true
			_slot_mobilia_pressionado.iniciar_arrasto_da_casa()
		if _arrastando_mobilia_da_casa:
			_slot_mobilia_pressionado.mover_arrasto_da_casa(mouse_mundo)
		return
	if _arrastando_mobilia_da_casa:
		var mouse_tela := get_viewport().get_mouse_position()
		if inventario.get_global_rect().has_point(mouse_tela):
			for c in criaturas:
				if slots_atividade.get(c) == _slot_mobilia_pressionado:
					GameState.atividades_do_dia.erase(criaturas.find(c))
					slots_atividade.erase(c)
			_slot_mobilia_pressionado.remover()
			inventario.atualizar()
			_atualizar_atributos_cena()
		_slot_mobilia_pressionado.cancelar_arrasto_da_casa()
		_slot_mobilia_pressionado = null
		_arrastando_mobilia_da_casa = false
		_atualizar_guias()
	else:
		_slot_mobilia_pressionado = null

func _arrastar_criatura(delta: float) -> void:
	# O jogador pode levar o mandinho para fora do piso; ao soltar, ele volta
	# andando para a area permitida em vez de ser teletransportado de volta.
	var destino := get_global_mouse_position().clamp(to_global(quarto.position), to_global(quarto.end))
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
	var retornando := bool(_retornando_para_area.get(c, false))
	if not c.pode_andar and not retornando:
		c.scale = c.scale.lerp(Vector2.ONE * _escala_atual(c), clampf(delta * velocidade_transicao_escala, 0.0, 1.0))
		return
	var limites := _limites_movimento(c)
	var destino_area := c.global_position.clamp(limites.position, limites.end)
	if retornando or not limites.has_point(c.global_position):
		_retornando_para_area[c] = true
		retornando = true
		c.direcao = (destino_area - c.global_position).normalized()

	c.velocity = c.direcao * (maxf(float(c.creature_dados.creature_speed), 40.0) if retornando else c.creature_dados.creature_speed)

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

	if retornando:
		c.trocar_direcao_timer = maxf(c.trocar_direcao_timer, 0.1)
	else:
		c.trocar_direcao_timer -= delta
		if c.trocar_direcao_timer <= 0:
			c._sortear_nova_direcao()

	c.move_and_slide()
	_checar_paredes(c)
	_limitar_movimento(c)
	if retornando and _limites_movimento(c).has_point(c.global_position):
		_retornando_para_area.erase(c)
		c._sortear_nova_direcao()

func _limites_movimento(c: CreatureBattleTemplate) -> Rect2:
	var escala := Vector2(absf(c.scale.x), absf(c.scale.y))
	var margem := Vector2(14.0, 14.0) * escala
	var inicio := to_global(area_piso.position) + margem
	var fim := to_global(area_piso.end) - margem
	return Rect2(inicio, fim - inicio)

func _limitar_movimento(c: CreatureBattleTemplate) -> void:
	var limites := _limites_movimento(c)
	var posicao_anterior := c.global_position
	if bool(_retornando_para_area.get(c, false)):
		return
	var posicao_limitada := posicao_anterior.clamp(limites.position, limites.end)
	if posicao_limitada.distance_squared_to(posicao_anterior) <= 0.01:
		return
	c.global_position = posicao_limitada
	c.direcao = (limites.get_center() - posicao_limitada).normalized()
	c.trocar_direcao_timer = 0.5
	c.velocity = Vector2.ZERO

func _checar_paredes(c: CreatureBattleTemplate) -> void:
	for i in c.get_slide_collision_count():
		var colisao := c.get_slide_collision(i)
		var objeto := colisao.get_collider() as Node
		if objeto != null and objeto.is_in_group("limite"):
			var limites := _limites_movimento(c)
			var destino := c.global_position.clamp(limites.position, limites.end)
			c.direcao = (destino - c.global_position).normalized()
			if c.direcao == Vector2.ZERO:
				c.direcao = (limites.get_center() - c.global_position).normalized()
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
	_mobilia_em_arrasto = m
	inventario.hide()
	for slot in _slots():
		slot.destacar(m)
	_atualizar_guias()

func _ao_soltar_mobilia(m: mobiliaRS) -> void:
	_arrastando_mobilia = false
	_mobilia_em_arrasto = null
	for slot in _slots():
		slot.limpar_destaque()

	var ponto := get_global_mouse_position()
	var colocado := false
	for slot in _slots():
		if slot.contem_ponto(ponto) and slot.colocar(m):
			colocado = true
			break

	inventario.show()
	_atualizar_atributos_cena()
	_atualizar_guias()
	if _tutorial_colocacao_movel:
		if colocado and m == GameState.tutorial_primeiro_movel and GameState.mobilias_colocadas.values().has(m):
			_finalizar_tutorial_colocacao_movel()
		else:
			_tutorial_casa_passo = 1
			_tutorial_casa_mensagem = 0
			_tutorial_casa_passos[1]["alvo"] = inventario.obter_slot_mobilia(GameState.tutorial_primeiro_movel)
			_atualizar_dialogo_tutorial_casa()
			_atualizar_spotlight_casa(1.0)

func _finalizar_tutorial_colocacao_movel() -> void:
	_tutorial_casa_ativo = false
	_tutorial_colocacao_movel = false
	GameState.tutorial_colocacao_movel_pendente = false
	GameState.tutorial_jornada_ativa = false
	GameState.tutorial_primeiro_movel = null
	if is_instance_valid(_tutorial_spotlight_layer):
		_tutorial_spotlight_layer.queue_free()

func _atualizar_guias() -> void:
	for slot in _slots():
		slot.mostrar_guia(_arrastando_mobilia and slot.mobilia == null)
		var existe_atividade := GameState.dias_restantes > 0 and not resumo.visible and not slot.atributo_treino().is_empty()
		var atividade_registrada: bool = GameState.atividades_do_dia.values().has(slot.chave())
		var atividade_em_andamento: bool = slots_atividade.values().has(slot)
		if existe_atividade and atividade_registrada:
			existe_atividade = false
		var estado_treinamento := 0
		if atividade_em_andamento:
			estado_treinamento = 2
		elif atividade_registrada:
			estado_treinamento = 3
		elif existe_atividade:
			estado_treinamento = 1
		slot.mostrar_estado_treinamento(estado_treinamento)
		var pode_guardar := inventario.visible and slot.mobilia != null
		var pode_colocar := false
		if slot.mobilia == null:
			if _mobilia_em_arrasto != null:
				pode_colocar = slot.aceita(_mobilia_em_arrasto)
			elif inventario.visible:
				for mobilia_inventario in GameState.inventario:
					if slot.aceita(mobilia_inventario):
						pode_colocar = true
						break
		slot.mostrar_indicador_interacao(pode_guardar or pode_colocar)

func _nome_criatura() -> String:
	var n = criatura.creature_dados.get("creature_name")
	return str(n) if n != null else "o mandinho"

func _area_slot_tela(slot: SlotMobilia) -> Rect2:
	var r := Rect2(slot.global_position + Vector2(-slot.tamanho.x / 2.0, 0), slot.tamanho)
	var ct := get_viewport().get_canvas_transform()
	var p0 := ct * r.position
	var p1 := ct * r.end
	return Rect2(p0, p1 - p0)

func _manter_no_slot(c: CreatureBattleTemplate, slot: SlotMobilia, delta: float) -> void:
	c.global_position = _ponto_de_treino_dentro_da_area(c, slot)
	c.velocity = Vector2.ZERO
	c.scale = c.scale.lerp(Vector2.ONE * _escala_atual(c), clampf(delta * velocidade_transicao_escala, 0.0, 1.0))

func _ponto_de_treino(slot: SlotMobilia) -> Vector2:
	return slot.global_position + Vector2(0, slot.tamanho.y / 2.0)

func _ponto_de_treino_dentro_da_area(c: CreatureBattleTemplate, slot: SlotMobilia) -> Vector2:
	var limites := _limites_movimento(c)
	return _ponto_de_treino(slot).clamp(limites.position, limites.end)

func _area_atividade_na_area(c: CreatureBattleTemplate, slot: SlotMobilia) -> Rect2:
	var ponto := _ponto_de_treino_dentro_da_area(c, slot)
	return Rect2(ponto - slot.tamanho * 0.5, slot.tamanho)

func _checar_treino() -> void:
	if GameState.dias_restantes <= 0 or resumo.visible:
		return
	for slot in _slots():
		var atividade_tipo := slot.atributo_treino()
		var dentro_do_slot := slot.contem_ponto(criatura.global_position)
		var dentro_do_ponto_no_piso := _area_atividade_na_area(criatura, slot).has_point(criatura.global_position)
		if atividade_tipo == "" or (not dentro_do_slot and not dentro_do_ponto_no_piso):
			continue
		var indice := criaturas.find(criatura)
		var atividade := "Trabalhar" if atividade_tipo == "Trabalhar" else slot.chave()
		if indice < 0 or not GameState.registrar_atividade_do_dia(indice, atividade):
			return
		slots_atividade[criatura] = slot
		criatura.global_position = _ponto_de_treino_dentro_da_area(criatura, slot)
		criatura.velocity = Vector2.ZERO
		_atualizar_dias()
		_atualizar_guias()
		return

func _passar_dia() -> void:
	var resultado: Dictionary = GameState.passar_dia()
	if not bool(resultado.get("ok", false)):
		label_dias.text = GameState.texto_sem_acentos(str(resultado.get("erro", "NAO FOI POSSIVEL PASSAR O DIA.")))
		return
	botao_passar_dia.disabled = true
	_atualizar_atributos_cena()
	slots_atividade.clear()
	_atualizar_guias()
	_atualizar_dias()
	var resultados_treino: Dictionary = resultado.get("resultados_treino", {})
	for i in range(criaturas.size()):
		var detalhe: Dictionary = resultados_treino.get(i, {})
		var qualidade := str(detalhe.get("qualidade", "neutro"))
		criaturas[i].animar_reacao_treinamento(qualidade)
	await _mostrar_vinheta_resultado(resultados_treino, int(resultado.get("recompensa", 0)))
	await _processar_evolucoes_do_dia()
	botao_passar_dia.disabled = false
	if GameState.dias_restantes <= 0:
		_mostrar_resumo()

func _processar_evolucoes_do_dia() -> void:
	for indice in range(GameState.mandinhos.size()):
		var evolucao: Dictionary = GameState.evoluir_mandinho(indice)
		if evolucao.is_empty():
			continue
		var dados_antes := evolucao["antes"] as CreatureResource
		var dados_depois := evolucao["depois"] as CreatureResource
		var personagem := evolucao["criatura"] as CreatureResource
		if indice < criaturas.size():
			var vida_atual := criaturas[indice].creature_dados.creature_current_hp
			var dados_cena := GameState.aplicar_bonus_mobilias(personagem)
			criaturas[indice]._carregar_creature_data(dados_cena)
			dados_cena.creature_current_hp = mini(vida_atual, dados_cena.creature_max_hp)
			criaturas[indice].update_life_bar()
			if radar_chart != null and radar_chart.visible:
				radar_chart.set_creature(dados_cena)
		await _mostrar_animacao_evolucao(dados_antes, dados_depois)

func _mostrar_animacao_evolucao(antes: CreatureResource, depois: CreatureResource) -> void:
	if antes == null or depois == null or antes.creature_sprite_sheet == null or depois.creature_sprite_sheet == null:
		return
	var camada_ui: CanvasLayer = $UI
	var ui_estava_visivel := camada_ui.visible
	camada_ui.hide()
	var tela := CENA_EVOLUCAO.instantiate() as EvolutionScreen
	tela.configurar(antes, depois)
	get_tree().root.add_child(tela)
	await tela.evolution_finished
	tela.queue_free()
	camada_ui.visible = ui_estava_visivel

func _mostrar_vinheta_resultado(resultados: Dictionary, recompensa: int) -> void:
	var camada := CanvasLayer.new()
	camada.layer = 30
	add_child(camada)
	var raiz := Control.new()
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	raiz.modulate.a = 0.0
	camada.add_child(raiz)

	var fundo := ColorRect.new()
	fundo.color = Color("#110b26")
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(fundo)
	var linhas_fundo := ColorRect.new()
	linhas_fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	linhas_fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = SHADER_EVOLUCAO
	material.set_shader_parameter("cor_linha", Color("#5f446b"))
	material.set_shader_parameter("linhas", 16.0)
	material.set_shader_parameter("velocidade", 0.5)
	material.set_shader_parameter("espessura", 0.45)
	material.set_shader_parameter("densidade", 0.65)
	material.set_shader_parameter("vertical", false)
	linhas_fundo.material = material
	raiz.add_child(linhas_fundo)

	var viewport_size := get_viewport_rect().size
	var indices_exibicao: Array[int] = []
	for i in range(criaturas.size()):
		var dado: Dictionary = resultados.get(i, {})
		if str(dado.get("atividade", "")) != "descanso":
			indices_exibicao.append(i)
	if indices_exibicao.is_empty():
		for i in range(criaturas.size()):
			indices_exibicao.append(i)

	var sprites_reacao: Array[AnimatedSprite2D] = []
	var qualidades_reacao: Array[String] = []
	for posicao in range(indices_exibicao.size()):
		var indice: int = indices_exibicao[posicao]
		var dados: CreatureResource = criaturas[indice].creature_dados
		if dados == null or dados.creature_sprite_sheet == null:
			continue
		var sprite_reacao := AnimatedSprite2D.new()
		sprite_reacao.sprite_frames = dados.creature_sprite_sheet
		var animacoes := dados.creature_sprite_sheet.get_animation_names()
		if animacoes.is_empty():
			continue
		sprite_reacao.animation = animacoes[0]
		sprite_reacao.stop()
		sprite_reacao.frame = 0
		sprite_reacao.scale = Vector2.ONE * 4.0
		sprite_reacao.z_index = 10
		if indices_exibicao.size() == 1:
			sprite_reacao.position = Vector2(viewport_size.x * 0.5, viewport_size.y * 0.48)
		else:
			var ponto_x := viewport_size.x * (0.29 if posicao == 0 else 0.71)
			sprite_reacao.position = Vector2(ponto_x, viewport_size.y * 0.48)
		raiz.add_child(sprite_reacao)
		sprites_reacao.append(sprite_reacao)
		var detalhe: Dictionary = resultados.get(indice, {})
		qualidades_reacao.append(str(detalhe.get("qualidade", "neutro")))

	var faixa_superior := _criar_faixa_vinheta(raiz, Control.PRESET_TOP_WIDE, 0.0, 62.0)
	faixa_superior.color = Color.BLACK
	var faixa_inferior := _criar_faixa_vinheta(raiz, Control.PRESET_BOTTOM_WIDE, -86.0, 0.0)
	faixa_inferior.color = Color.BLACK

	for posicao in range(indices_exibicao.size()):
		var indice: int = indices_exibicao[posicao]
		var dados: CreatureResource = criaturas[indice].creature_dados
		var detalhe: Dictionary = resultados.get(indice, {})
		var nome := GameState.texto_sem_acentos(dados.creature_name) if dados != null else "Mandinho %d" % (indice + 1)
		var texto_resultado := "DIA DE DESCANSO"
		match str(detalhe.get("atividade", "descanso")):
			"treino":
				var qualidade := str(detalhe.get("qualidade", "bom")).capitalize()
				var linhas: Array[String] = []
				for ganho: Dictionary in detalhe.get("atributos", []):
					var antes: Variant = ganho.get("antes", 0)
					var depois: Variant = ganho.get("depois", 0)
					var atributo := str(ganho.get("atributo", "Atributo"))
					var valor_antes := "%.0f%%" % (float(antes) * 100.0) if bool(ganho.get("percentual", false)) else _fmt(antes)
					var valor_depois := "%.0f%%" % (float(depois) * 100.0) if bool(ganho.get("percentual", false)) else _fmt(depois)
					linhas.append("%s: %s %s %s" % [atributo, valor_antes, String.chr(8594), valor_depois])
				texto_resultado = GameState.texto_sem_acentos("%s\n%s" % [qualidade, "\n".join(PackedStringArray(linhas))])
			"trabalho":
				texto_resultado = "TRABALHOU HOJE"
		var label_resultado := Label.new()
		label_resultado.text = GameState.texto_sem_acentos("%s\n%s" % [nome, texto_resultado])
		label_resultado.add_theme_font_override("font", FONTE_EVOLUCAO)
		label_resultado.add_theme_font_size_override("font_size", 14 if indices_exibicao.size() == 1 else 11)
		label_resultado.add_theme_color_override("font_color", Color("#fddfb6"))
		label_resultado.add_theme_color_override("font_outline_color", Color.BLACK)
		label_resultado.add_theme_constant_override("outline_size", 3)
		label_resultado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label_resultado.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label_resultado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label_resultado.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if indices_exibicao.size() == 1:
			label_resultado.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			label_resultado.offset_left = 18.0
			label_resultado.offset_right = -18.0
			label_resultado.offset_top = -76.0
			label_resultado.offset_bottom = -30.0
		else:
			label_resultado.anchor_left = 0.0 if posicao == 0 else 0.5
			label_resultado.anchor_right = 0.5 if posicao == 0 else 1.0
			label_resultado.anchor_top = 1.0
			label_resultado.anchor_bottom = 1.0
			label_resultado.offset_left = 12.0 if posicao == 0 else 4.0
			label_resultado.offset_right = -4.0 if posicao == 0 else -12.0
			label_resultado.offset_top = -76.0
			label_resultado.offset_bottom = -30.0
		label_resultado.modulate.a = 0.0
		label_resultado.z_index = 20
		raiz.add_child(label_resultado)
		var revelar_texto := create_tween()
		revelar_texto.tween_property(label_resultado, "modulate:a", 1.0, 0.2)

	if recompensa > 0:
		var recompensa_label := Label.new()
		recompensa_label.text = "+%d DINHEIRO" % recompensa
		recompensa_label.add_theme_font_override("font", FONTE_EVOLUCAO)
		recompensa_label.add_theme_font_size_override("font_size", 12)
		recompensa_label.add_theme_color_override("font_color", Color("#ffc944"))
		recompensa_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		recompensa_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		recompensa_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		recompensa_label.offset_top = 12.0
		recompensa_label.offset_bottom = 38.0
		recompensa_label.z_index = 20
		raiz.add_child(recompensa_label)

	var entrada := create_tween()
	entrada.tween_property(raiz, "modulate:a", 1.0, 0.16)
	await entrada.finished
	for etapa in range(4):
		await get_tree().create_timer(0.24).timeout
		for i in range(sprites_reacao.size()):
			var frame_reacao := 0
			if etapa % 2 == 1 and qualidades_reacao[i] == "excelente":
				frame_reacao = 1
			elif etapa % 2 == 1 and qualidades_reacao[i] == "ruim":
				frame_reacao = 3
			if frame_reacao < sprites_reacao[i].sprite_frames.get_frame_count(sprites_reacao[i].animation):
				sprites_reacao[i].frame = frame_reacao
	var botao_continuar := Button.new()
	botao_continuar.text = "CONTINUAR"
	botao_continuar.custom_minimum_size = Vector2(122.0, 34.0)
	botao_continuar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	botao_continuar.offset_left = -138.0
	botao_continuar.offset_top = 14.0
	botao_continuar.offset_right = -16.0
	botao_continuar.offset_bottom = 48.0
	botao_continuar.add_theme_font_override("font", FONTE_EVOLUCAO)
	botao_continuar.add_theme_font_size_override("font_size", 10)
	botao_continuar.add_theme_color_override("font_color", Color("#fddfb6"))
	botao_continuar.add_theme_color_override("font_hover_color", Color("#ffc944"))
	botao_continuar.add_theme_stylebox_override("normal", _estilo_vinheta(Color("#3c2c43"), Color("#9a7ba9"), 6, 2, 6))
	botao_continuar.add_theme_stylebox_override("hover", _estilo_vinheta(Color("#5f446b"), Color("#ffc944"), 6, 2, 6))
	botao_continuar.add_theme_stylebox_override("pressed", _estilo_vinheta(Color("#110b28"), Color("#ffc944"), 6, 2, 6))
	botao_continuar.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	botao_continuar.z_index = 30
	raiz.add_child(botao_continuar)
	await botao_continuar.pressed
	var saida := create_tween()
	saida.tween_property(raiz, "modulate:a", 0.0, 0.18)
	await saida.finished
	camada.queue_free()

func _estilo_vinheta(cor: Color, borda: Color, raio: int, esp: int, margem: int = 0) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = cor
	estilo.border_color = borda
	estilo.set_corner_radius_all(raio)
	estilo.set_border_width_all(esp)
	estilo.set_content_margin_all(margem)
	return estilo

func _criar_faixa_vinheta(parent: Control, preset: int, offset_top: float, offset_bottom: float) -> ColorRect:
	var faixa := ColorRect.new()
	faixa.set_anchors_and_offsets_preset(preset)
	faixa.offset_top = offset_top
	faixa.offset_bottom = offset_bottom
	faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	faixa.z_index = 15
	parent.add_child(faixa)
	return faixa

func _atualizar_atributos_cena() -> void:
	for c in criaturas:
		var indice := criaturas.find(c)
		if indice < 0 or indice >= GameState.mandinhos.size() or c.creature_dados == null:
			continue
		var atual := c.creature_dados
		var atualizado := GameState.aplicar_bonus_mobilias(GameState.mandinhos[indice])
		atual.creature_max_hp = atualizado.creature_max_hp
		atual.creature_attack = atualizado.creature_attack
		atual.creature_defense = atualizado.creature_defense
		atual.creature_speed = atualizado.creature_speed
		atual.creature_luck = atualizado.creature_luck
		atual.reducao_cooldown_mobilias = atualizado.reducao_cooldown_mobilias
		atual.reducao_cooldown_treinada = atualizado.reducao_cooldown_treinada
		atual.creature_current_hp = mini(atual.creature_current_hp, atual.creature_max_hp)
		atual.hp_changed.emit()
		if radar_chart != null and radar_chart.visible:
			radar_chart.set_creature(atual)

func _mostrar_resumo() -> void:
	var itens: Array = []
	for atributo in GameState.ciclo:
		var reg: Dictionary = GameState.ciclo[atributo]
		var ganho = reg["depois"] - reg["antes"]
		var n: int = reg["treinos"]
		var e_cooldown := str(atributo).contains("COOLDOWN")
		var antes_texto := "%.0f%%" % (float(reg["antes"]) * 100.0) if e_cooldown else _fmt(reg["antes"])
		var depois_texto := "%.0f%%" % (float(reg["depois"]) * 100.0) if e_cooldown else _fmt(reg["depois"])
		var ganho_texto := "+%.0f%%" % (float(ganho) * 100.0) if e_cooldown else "+%s" % _fmt(ganho)
		var txt := "%s → %s (%s) / %d %s" % [antes_texto, depois_texto, ganho_texto, n, "TREINO" if n == 1 else "TREINOS"]
		itens.append([atributo, txt])
	resumo.mostrar(itens)
	_atualizar_guias()

func _ir_para_batalha() -> void:
	GameState.novo_ciclo()
	if GameState.campanha_ativa:
		GameState.abrir_mapa_campanha("battle")
	else:
		get_tree().change_scene_to_file(CENA_BATALHA)

func _atualizar_dias() -> void:
	label_dias.text = "DIA %d/5" % mini(GameState.dia_atual + 1, 5)

func _fmt(v) -> String:
	return str(v) if v is int else str(snappedf(v, 0.1))

func _criar_hud_dias() -> void:
	var caixa := PanelContainer.new()
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color("#110b28", 0.9)
	estilo.border_color = Color("#9a7ba9")
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(5)
	estilo.set_content_margin_all(3)
	caixa.add_theme_stylebox_override("panel", estilo)

	label_dias = Label.new()
	label_dias.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_dias.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_dias.add_theme_color_override("font_color", Color("#ffc944"))
	label_dias.add_theme_font_size_override("font_size", 12)
	caixa.add_child(label_dias)

	# Coluna no canto superior direito: dia e botão para processar atividades.
	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_theme_constant_override("separation", 3)
	coluna.add_child(caixa)

	botao_passar_dia = ConfirmacaoBatalhaPanel.criar_botao("Passar o Dia")
	botao_passar_dia.custom_minimum_size = Vector2(122, 30)
	botao_passar_dia.add_theme_font_size_override("font_size", 11)
	botao_passar_dia.pressed.connect(_passar_dia)
	coluna.add_child(botao_passar_dia)

	var dica_treino := Label.new()
	dica_treino.text = GameState.texto_sem_acentos("Arraste um mandinho para a mobília e passe o dia para treinar")
	dica_treino.custom_minimum_size = Vector2(122, 0)
	dica_treino.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dica_treino.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dica_treino.add_theme_font_size_override("font_size", 8)
	dica_treino.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.68))
	dica_treino.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_child(dica_treino)

	$UI.add_child(coluna)
	coluna.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	coluna.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_atualizar_dias()

func _criar_tooltip_atividade() -> void:
	tooltip_atividade = Label.new()
	tooltip_atividade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_atividade.add_theme_font_size_override("font_size", 10)
	tooltip_atividade.add_theme_color_override("font_color", Color("#fff0cf"))
	tooltip_atividade.add_theme_color_override("font_outline_color", Color("#24192d"))
	tooltip_atividade.add_theme_constant_override("outline_size", 3)
	tooltip_atividade.hide()
	$UI.add_child(tooltip_atividade)

func _atualizar_tooltip_atividade() -> void:
	if _tutorial_casa_ativo or (resumo != null and resumo.visible):
		tooltip_atividade.hide()
		return
	for slot in _slots():
		if not slot.contem_ponto(get_global_mouse_position()):
			continue
		var atividade := GameState.texto_sem_acentos(slot.atividade_descricao())
		if atividade.is_empty():
			break
		tooltip_atividade.text = atividade
		tooltip_atividade.reset_size()
		var mouse := get_viewport().get_mouse_position() + Vector2(12, 12)
		var limite := get_viewport_rect().size - tooltip_atividade.get_combined_minimum_size() - Vector2(6, 6)
		tooltip_atividade.position = mouse.clamp(Vector2(6, 6), limite)
		tooltip_atividade.show()
		return
	tooltip_atividade.hide()
