extends Node2D

const CENA_LOJA := "res://scenes/loja_scenes/loja_mandinhos.tscn"
const CENA_BATALHA := "res://scenes/battle.tscn"
const FONTE_EVOLUCAO: Font = preload("res://assets/sprites/effects/fonteff.png")
const SHADER_EVOLUCAO: Shader = preload("res://scripts/ui/evolution_screen.gdshader")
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
var slots_atividade: Dictionary = {}
var criaturas: Array[CreatureBattleTemplate] = []
var _dados_originais := {}   # criatura em cena -> CreatureResource no GameState
var _tempo_animacao := {}    # criatura em cena -> fase do squash
var arrastando := false
var _arrastando_mobilia := false
var label_dias: Label
var tooltip_atividade: Label
var resumo: ResumoTreinoPanel
var botao_passar_dia: Button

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
	radar_chart.custom_minimum_size = Vector2(92.0, 92.0)
	$UI.add_child(radar_chart)
	$UI.move_child(radar_chart, 0)
	radar_chart.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	radar_chart.offset_left = 8.0
	radar_chart.offset_top = -100.0
	radar_chart.offset_right = 100.0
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
	# O inventário de criaturas continua acessível pelo TAB.
	_alternar_inventario_mandinhos()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		for slot in _slots():
			if slot.mobilia != null and slot.contem_ponto(get_global_mouse_position()):
				for c in criaturas:
					if slots_atividade.get(c) == slot:
						GameState.atividades_do_dia.erase(criaturas.find(c))
						slots_atividade.erase(c)
				slot.remover()
				inventario.atualizar()
				_fechar_outros_paineis(inventario)
				inventario.show()
				_atualizar_atributos_cena()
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
		if slots_atividade.has(c) and not (c == criatura and arrastando):
			_manter_no_slot(c, slots_atividade[c], delta)
		elif c == criatura and arrastando:
			_arrastar_criatura(delta)
		else:
			_mover_criatura(c, delta)

func _process(_delta: float) -> void:
	_atualizar_tooltip_atividade()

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
	_atualizar_atributos_cena()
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

func _manter_no_slot(c: CreatureBattleTemplate, slot: SlotMobilia, delta: float) -> void:
	c.global_position = _ponto_de_treino(slot)
	c.velocity = Vector2.ZERO
	c.scale = c.scale.lerp(Vector2.ONE * _escala_atual(c), clampf(delta * velocidade_transicao_escala, 0.0, 1.0))

func _ponto_de_treino(slot: SlotMobilia) -> Vector2:
	return slot.global_position + Vector2(0, slot.tamanho.y / 2.0)

func _checar_treino() -> void:
	if GameState.dias_restantes <= 0 or resumo.visible:
		return
	for slot in _slots():
		var atividade_tipo := slot.atributo_treino()
		if atividade_tipo == "" or not slot.contem_ponto(criatura.global_position):
			continue
		var indice := criaturas.find(criatura)
		var atividade := "Trabalhar" if atividade_tipo == "Trabalhar" else slot.chave()
		if indice < 0 or not GameState.registrar_atividade_do_dia(indice, atividade):
			return
		slots_atividade[criatura] = slot
		criatura.global_position = _ponto_de_treino(slot)
		criatura.velocity = Vector2.ZERO
		_atualizar_dias()
		return

func _passar_dia() -> void:
	var resultado: Dictionary = GameState.passar_dia()
	if not bool(resultado.get("ok", false)):
		label_dias.text = str(resultado.get("erro", "Não foi possível passar o dia."))
		return
	botao_passar_dia.disabled = true
	_atualizar_atributos_cena()
	slots_atividade.clear()
	if int(resultado.get("recompensa", 0)) > 0:
		label_dias.text = "Dia concluído: +$100"
	else:
		_atualizar_dias()
	var resultados_treino: Dictionary = resultado.get("resultados_treino", {})
	for i in range(criaturas.size()):
		var detalhe: Dictionary = resultados_treino.get(i, {})
		var qualidade := str(detalhe.get("qualidade", "neutro"))
		criaturas[i].animar_reacao_treinamento(qualidade)
	await _mostrar_vinheta_resultado(resultados_treino, int(resultado.get("recompensa", 0)))
	botao_passar_dia.disabled = false
	if GameState.dias_restantes <= 0:
		_mostrar_resumo()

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
		var nome := dados.creature_name if dados != null else "Mandinho %d" % (indice + 1)
		var texto_resultado := "Dia de descanso"
		match str(detalhe.get("atividade", "descanso")):
			"treino":
				var qualidade := str(detalhe.get("qualidade", "bom")).capitalize()
				var atributo := str(detalhe.get("atributo", "Atributo"))
				var antes: Variant = detalhe.get("antes", 0)
				var depois: Variant = detalhe.get("depois", 0)
				texto_resultado = "%s\n%s: %s → %s" % [qualidade, atributo, _fmt(antes), _fmt(depois)]
			"trabalho":
				texto_resultado = "Trabalhou hoje"
		var label_resultado := Label.new()
		label_resultado.text = "%s\n%s" % [nome, texto_resultado]
		label_resultado.add_theme_font_override("font", FONTE_EVOLUCAO)
		label_resultado.add_theme_font_size_override("font_size", 16 if indices_exibicao.size() == 1 else 13)
		label_resultado.add_theme_color_override("font_color", Color("#fddfb6"))
		label_resultado.add_theme_color_override("font_outline_color", Color.BLACK)
		label_resultado.add_theme_constant_override("outline_size", 3)
		label_resultado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label_resultado.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label_resultado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if indices_exibicao.size() == 1:
			label_resultado.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			label_resultado.offset_left = 18.0
			label_resultado.offset_right = -18.0
			label_resultado.offset_top = -82.0
			label_resultado.offset_bottom = -4.0
		else:
			label_resultado.anchor_left = 0.0 if posicao == 0 else 0.5
			label_resultado.anchor_right = 0.5 if posicao == 0 else 1.0
			label_resultado.anchor_top = 1.0
			label_resultado.anchor_bottom = 1.0
			label_resultado.offset_left = 12.0 if posicao == 0 else 4.0
			label_resultado.offset_right = -4.0 if posicao == 0 else -12.0
			label_resultado.offset_top = -82.0
			label_resultado.offset_bottom = -4.0
		label_resultado.modulate.a = 0.0
		label_resultado.z_index = 20
		raiz.add_child(label_resultado)
		var revelar_texto := create_tween()
		revelar_texto.tween_property(label_resultado, "modulate:a", 1.0, 0.2)

	if recompensa > 0:
		var recompensa_label := Label.new()
		recompensa_label.text = "+$%d" % recompensa
		recompensa_label.add_theme_font_override("font", FONTE_EVOLUCAO)
		recompensa_label.add_theme_font_size_override("font_size", 14)
		recompensa_label.add_theme_color_override("font_color", Color("#ffc944"))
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
	var saida := create_tween()
	saida.tween_property(raiz, "modulate:a", 0.0, 0.18)
	await saida.finished
	camada.queue_free()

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
		atual.reducao_cooldown_mobilias = atualizado.reducao_cooldown_mobilias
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
	label_dias.text = "Dia %d/5" % mini(GameState.dia_atual + 1, 5)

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
	label_dias.add_theme_font_size_override("font_size", 14)
	caixa.add_child(label_dias)

	# Coluna no canto superior direito: dia e botão para processar atividades.
	var coluna := VBoxContainer.new()
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coluna.add_theme_constant_override("separation", 3)
	coluna.add_child(caixa)

	botao_passar_dia = ConfirmacaoBatalhaPanel.criar_botao("Passar o Dia")
	botao_passar_dia.custom_minimum_size = Vector2(122, 30)
	botao_passar_dia.add_theme_font_size_override("font_size", 13)
	botao_passar_dia.pressed.connect(_passar_dia)
	coluna.add_child(botao_passar_dia)

	$UI.add_child(coluna)
	coluna.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	coluna.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_atualizar_dias()

func _criar_tooltip_atividade() -> void:
	tooltip_atividade = Label.new()
	tooltip_atividade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_atividade.add_theme_font_size_override("font_size", 12)
	tooltip_atividade.add_theme_color_override("font_color", Color("#fff0cf"))
	tooltip_atividade.add_theme_color_override("font_outline_color", Color("#24192d"))
	tooltip_atividade.add_theme_constant_override("outline_size", 3)
	tooltip_atividade.hide()
	$UI.add_child(tooltip_atividade)

func _atualizar_tooltip_atividade() -> void:
	if resumo != null and resumo.visible:
		tooltip_atividade.hide()
		return
	for slot in _slots():
		if not slot.contem_ponto(get_global_mouse_position()):
			continue
		var atividade := slot.atividade_descricao()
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
