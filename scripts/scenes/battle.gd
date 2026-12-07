extends Node2D

const RECOMPENSA_VITORIA := 100
var batalha_encerrada := false

const FONTE_ANUNCIO: Font = preload("res://assets/sprites/effects/fonteff.png")
const SHEET_FUMIGA: Texture2D = preload("res://assets/sprites/creatures/fumiga.png")    
const FUMIGA_LARGURA := 64
const FUMIGA_ALTURA := 64
const FUMIGA_INDICE := 0
const time_player : int = 2
const time_cpu : int = 3
const MAPAS := {
	"floresta": preload("res://scenes/forest_map.tscn"),
	"gelo": preload("res://scenes/ice_map.tscn"),
	"halloween": preload("res://scenes/halloween_map.tscn"),
}
const CENA_EVOLUCAO := preload("res://scenes/evolution_screen.tscn")
const PASTA_CREATURES := "res://resources/creatures/"

# Quanto (em pixels) outro inimigo precisa estar mais perto para o mandinho trocar de alvo
const MARGEM_TROCA_ALVO := 20.0

var jogadores: Array[CreatureBattleTemplate] = []
var inimigos: Array[CreatureBattleTemplate] = []
var timer_aceleracao: Timer

func _ready() -> void:
	Engine.time_scale = 1.0
	timer_aceleracao = Timer.new()
	timer_aceleracao.wait_time = 5.0
	timer_aceleracao.one_shot = false
	timer_aceleracao.ignore_time_scale = true
	timer_aceleracao.timeout.connect(_acelerar_batalha)
	add_child(timer_aceleracao)
	var chave: String = MAPAS.keys().pick_random()
	var mapa: MapaBase = MAPAS[chave].instantiate()
	add_child(mapa)
	move_child(mapa, 0)
	await get_tree().physics_frame

	var dados_jogador := _mandinhos_do_jogador()
	var dados_cpu := _sortear_creatures_cpu(dados_jogador, _quantidade_inimigos(dados_jogador.size()))

	jogadores = _preparar_time([$CreaturePlayerUm, $CreaturePlayerDois], dados_jogador, [mapa.spawn_player, mapa.spawn_player_dois], time_player, time_cpu, GameState.itens_equipados)
	inimigos = _preparar_time([$CreatureCpuUm, $CreatureCpuDois], dados_cpu, [mapa.spawn_cpu, mapa.spawn_cpu_dois], time_cpu, time_player)
	_atualizar_alvos()

	$Camera2D.definir_mapa(mapa.limites)
	$Camera2D.definir_alvos(jogadores + inimigos)

	var anuncio := AnuncioCreature.new()
	anuncio.fonte = FONTE_ANUNCIO
	add_child(anuncio)
	await _intro(mapa, anuncio)
	if not batalha_encerrada:
		timer_aceleracao.start()

func _acelerar_batalha() -> void:
	if not batalha_encerrada:
		Engine.time_scale += 0.2

func _restaurar_tempo_batalha() -> void:
	Engine.time_scale = 1.0
	if is_instance_valid(timer_aceleracao):
		timer_aceleracao.stop()

func _exit_tree() -> void:
	_restaurar_tempo_batalha()

func _mandinhos_do_jogador() -> Array[CreatureResource]:
	var lista: Array[CreatureResource] = GameState.mandinhos.duplicate()
	if lista.is_empty():
		lista.append(GameState.creature_escolhida)
	return lista

# Hoje a CPU usa a mesma quantidade do jogador. Para mudar a regra depois
# (ex.: primeira batalha com 1 inimigo, as seguintes sempre com 2), altere aqui.
func _quantidade_inimigos(quantidade_jogador: int) -> int:
	return quantidade_jogador

# Carrega os dados nos nós usados e remove da cena os que sobrarem.
func _preparar_time(nos: Array, dados: Array[CreatureResource], spawns: Array, meu_time: int, time_inimigo: int, itens: Array = []) -> Array[CreatureBattleTemplate]:
	var time: Array[CreatureBattleTemplate] = []
	for i in nos.size():
		var c: CreatureBattleTemplate = nos[i]
		if i >= dados.size():
			remove_child(c)
			c.queue_free()
			continue
		c.global_position = spawns[i].global_position
		# Os efeitos do item equipado alteram só esta cópia de batalha, nunca o mandinho salvo.
		var dados_batalha := GameState.aplicar_bonus_mobilias(dados[i])
		var efeitos := _efeitos_do_item(itens, i)
		for efeito in efeitos:
			efeito.modificar_atributos(dados_batalha)
		c._carregar_creature_data(dados_batalha)
		c.definir_efeitos(efeitos)
		c.definir_time(meu_time, [time_inimigo])
		c.creature_defeated.connect(_on_creature_defeated)
		time.append(c)
	return time

func _efeitos_do_item(itens: Array, indice: int) -> Array[ItemEffect]:
	var efeitos: Array[ItemEffect] = []
	if indice < itens.size() and itens[indice] != null:
		var carta := itens[indice] as CardResource
		var item := GameState.item_da_carta(carta)
		if item == null:
			push_warning("Nenhum ItemResource em %s para a carta '%s'." % [GameState.PASTA_ITENS, carta.card_name])
		else:
			efeitos.append_array(item.efeitos)
	return efeitos

func _esta_viva(c: CreatureBattleTemplate) -> bool:
	return c.creature_dados.creature_current_hp > 0

func _physics_process(_delta: float) -> void:
	if not batalha_encerrada:
		_atualizar_alvos()

# Cada mandinho vivo mira o adversário vivo mais próximo.
func _atualizar_alvos() -> void:
	_definir_alvos_do_time(jogadores, inimigos)
	_definir_alvos_do_time(inimigos, jogadores)

func _definir_alvos_do_time(time: Array[CreatureBattleTemplate], adversarios: Array[CreatureBattleTemplate]) -> void:
	for c in time:
		c.alvo = _escolher_alvo(c, adversarios) if _esta_viva(c) else null

func _escolher_alvo(c: CreatureBattleTemplate, adversarios: Array[CreatureBattleTemplate]) -> CreatureBattleTemplate:
	var melhor: CreatureBattleTemplate = null
	var menor_distancia := INF
	for adversario in adversarios:
		if not _esta_viva(adversario):
			continue
		var distancia := c.global_position.distance_to(adversario.global_position)
		# vantagem para o alvo atual: evita ficar alternando quando as distâncias são parecidas
		if adversario == c.alvo:
			distancia -= MARGEM_TROCA_ALVO
		if distancia < menor_distancia:
			menor_distancia = distancia
			melhor = adversario
	return melhor

func _intro(mapa: MapaBase, anuncio: AnuncioCreature) -> void:
	var cam: Camera2D = $Camera2D
	var todos := jogadores + inimigos
	var centro: Vector2 = mapa.limites.get_center()

	for c in todos:
		c.visible = false
		c.process_mode = Node.PROCESS_MODE_DISABLED

	cam.modo_manual = true
	cam.global_position = centro
	cam.zoom = Vector2(cam.zoom_min, cam.zoom_min)
	var zoom_foco: float = cam.zoom_min * 1.4

	await get_tree().create_timer(0.6, false).timeout
	await _apresentar_time(jogadores, anuncio, true, zoom_foco)
	await _apresentar_time(inimigos, anuncio, false, zoom_foco)
	await get_tree().create_timer(1.4, false).timeout

	await cam.focar(centro, cam.zoom_min, 0.9)
	var sprite_fumiga := _frame_do_sheet(SHEET_FUMIGA, FUMIGA_LARGURA, FUMIGA_ALTURA, FUMIGA_INDICE)
	await anuncio.mostrar_ready_fight(sprite_fumiga)
	cam.liberar()
	for c in todos:
		c.process_mode = Node.PROCESS_MODE_INHERIT

func _apresentar_time(time: Array[CreatureBattleTemplate], anuncio: AnuncioCreature, do_jogador: bool, zoom_foco: float) -> void:
	var meio := Vector2.ZERO
	for c in time:
		meio += c.global_position / time.size()
	await $Camera2D.focar(meio, zoom_foco, 0.9)

	for i in time.size():
		var c := time[i]
		await _spawnar(c)
		# empilha os cartões para os dois nomes não ficarem um sobre o outro
		anuncio.y_jogador = 0.7 - 0.22 * i
		anuncio.y_inimigo = 0.1 + 0.22 * i
		anuncio.mostrar(c.creature_dados.creature_name, _textura_creature(c.creature_dados), do_jogador)

func _on_creature_defeated(criatura: CreatureBattleTemplate) -> void:
	if batalha_encerrada:
		return

	# sai da física: não bloqueia o caminho nem absorve golpes
	criatura.set_deferred("collision_layer", 0)
	criatura.velocity = Vector2.ZERO
	criatura.life_bar.hide()

	var jogador_perdeu := not jogadores.any(_esta_viva)
	var cpu_perdeu := not inimigos.any(_esta_viva)
	if not jogador_perdeu and not cpu_perdeu:
		_atualizar_alvos()
		return

	batalha_encerrada = true
	_restaurar_tempo_batalha()
	_parar_criaturas()
	for c in (inimigos if jogador_perdeu else jogadores):
		if _esta_viva(c):
			c.anim_vitoria()

	if jogador_perdeu:
		_derrota()
	else:
		_vitoria()

func _parar_criaturas() -> void:
	for c in jogadores + inimigos:
		c.alvo = null          # para de atacar e de andar
		c.velocity = Vector2.ZERO
		# NÃO desativar o process_mode: senão a animação para junto

func _vitoria() -> void:
	GameState.adicionar_dinheiro(RECOMPENSA_VITORIA)
	LojaGlobal.sortear_loja()
	_mostrar_mensagem("VITORIA", Color(1.0, 0.85, 0.2))
	await get_tree().create_timer(7.0, false).timeout
	if GameState.campanha_ativa:
		GameState.registrar_vitoria_campanha()
		var destino := "ending" if GameState.batalhas_concluidas >= GameState.TOTAL_BATALHAS_CAMPANHA else "house"
		GameState.abrir_mapa_campanha(destino)
	else:
		get_tree().change_scene_to_file("res://scenes/loja_scenes/loja_mandinhos.tscn")

func _derrota() -> void:
	_mostrar_mensagem("DERROTA", Color(0.9, 0.2, 0.2))
	await get_tree().create_timer(7.0, false).timeout
	GameState.resetar()
	LojaGlobal.sortear_loja()   # nova partida: novas cartas e compras liberadas
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _mostrar_mensagem(texto: String, cor: Color) -> void:
	var camada := CanvasLayer.new()
	camada.layer = 20
	add_child(camada)

	var label := Label.new()
	label.text = texto
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONTE_ANUNCIO)   
	label.add_theme_font_size_override("font_size", 29)
	label.add_theme_color_override("font_color", cor)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	camada.add_child(label)

	# aparece com um fade rápido
	label.modulate.a = 0.0
	create_tween().tween_property(label, "modulate:a", 1.0, 0.4)

func _spawnar(c: Node2D) -> void:
	var escala_original: Vector2 = c.scale
	c.scale = Vector2.ZERO
	c.visible = true
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "scale", escala_original, 0.5)
	await t.finished

func _textura_creature(dados: CreatureResource) -> Texture2D:
	var frames: SpriteFrames = dados.creature_sprite_sheet
	if frames == null:
		return null
	var anim: StringName = &"idle"
	if not frames.has_animation(anim):
		var nomes := frames.get_animation_names()
		if nomes.is_empty():
			return null
		anim = nomes[0]
	return frames.get_frame_texture(anim, 0)

func _frame_do_sheet(sheet: Texture2D, largura: int, altura: int, indice: int) -> Texture2D:
	if sheet == null:
		return null
	var colunas := maxi(1, sheet.get_width() / largura)
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(
		(indice % colunas) * largura,
		floori(float(indice) / colunas) * altura,
		largura,
		altura
	)
	return atlas

# Um adversário por vaga, com a mesma forma do mandinho do jogador na mesma posição.
# Evita os mandinhos do jogador, repetidos na dupla e os da batalha anterior.
func _sortear_creatures_cpu(do_jogador: Array[CreatureResource], quantidade: int) -> Array[CreatureResource]:
	var nomes_jogador: Array = do_jogador.map(func(c): return c.creature_name)
	var anteriores := GameState.ultimo_adversario.split("|", false)
	var todas: Array[CreatureResource] = []
	for arquivo in DirAccess.get_files_at(PASTA_CREATURES):
		if arquivo.ends_with(".tres"):
			todas.append(load(PASTA_CREATURES + arquivo))

	var sorteadas: Array[CreatureResource] = []
	var nomes_sorteados := PackedStringArray()
	for i in quantidade:
		var referencia := do_jogador[i % do_jogador.size()]
		var candidatas := todas.filter(func(c): return c.creature_form == referencia.creature_form and not c.creature_name in nomes_jogador)
		var ineditas := candidatas.filter(func(c): return not c.creature_name in nomes_sorteados)
		if not ineditas.is_empty():
			candidatas = ineditas
		var sem_repetir := candidatas.filter(func(c): return not c.creature_name in anteriores)
		if not sem_repetir.is_empty():
			candidatas = sem_repetir

		var sorteada: CreatureResource = referencia if candidatas.is_empty() else candidatas.pick_random()
		sorteadas.append(sorteada)
		nomes_sorteados.append(sorteada.creature_name)

	GameState.ultimo_adversario = "|".join(nomes_sorteados)
	return sorteadas

# ===================== TRAILER (apague este bloco para remover) =====================
var _trocando := false

func _trailer_ligar() -> void:
	for c in jogadores + inimigos:
		if not c.creature_dados.hp_changed.is_connected(_trailer_on_hit):
			c.creature_dados.hp_changed.connect(_trailer_on_hit)

func _trailer_on_hit() -> void:
	if _trocando:
		return
	_trocando = true
	await get_tree().create_timer(0.2).timeout   # Breve delay do golpe acertar antes do corte
	_trailer_trocar()

func _trailer_trocar() -> void:
	get_tree().change_scene_to_packed(CENA_EVOLUCAO)
# =================== FIM DO TRAILER ===================
