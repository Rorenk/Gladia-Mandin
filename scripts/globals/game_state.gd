extends Node2D

signal itens_equipados_changed(indice: int)

const CREATURE_CATALOG = preload("res://scripts/globals/creature_catalog.gd")
const SHOP_RESOURCE_CATALOG = preload("res://scripts/globals/shop_resource_catalog.gd")
const MOBILIA_INICIAL: mobiliaRS = preload("res://resources/furnitune/halterLVL1.tres")

var dias_restantes: int = 5
var creature_escolhida: CreatureResource = null
var treinamento: bool = false
var tutorial_pendente: bool = false
var tutorial_casa_pendente: bool = false
var tutorial_jornada_ativa: bool = false
var tutorial_colocacao_movel_pendente: bool = false
var tutorial_primeiro_movel: mobiliaRS = null
var mapa_escolhido: String = ""
var inventario: Array[mobiliaRS] = []
var inventario_itens: Array[CardResource] = []
var mobilias_colocadas: Dictionary = {}	
var dinheiro: int = 100
var dia_atual: int = 0
var atividades_do_dia: Dictionary = {}
var ultimo_dia_pago: int = -1
var ciclo: Dictionary = {}
var ultimo_adversario: String = ""

const TOTAL_BATALHAS_CAMPANHA := 5

## Dificuldade fixa da campanha. O indice e batalhas_concluidas (0 = primeira batalha).
## "formas": uma entrada por inimigo, com a forma (1, 2 ou 3) do mandinho sorteado.
## "bonus_status": aumento percentual aplicado a todos os atributos (0.15 = +15%).
## O mandinho em si continua sendo sorteado; so a forma e os status seguem o plano.
const PLANO_BATALHAS := [
	{"formas": [1], "bonus_status": 0.0},        # 1a: 1 mandinho de forma 1, status base
	{"formas": [1, 1], "bonus_status": 0.15},    # 2a: 2 de forma 1, status +15%
	{"formas": [2, 1], "bonus_status": -0.15},     # 3a: 1 evoluido (forma 2) e 1 de forma 1
	{"formas": [2, 2], "bonus_status": -0.10},     # 4a: 2 de forma 2
	{"formas": [3, 3], "bonus_status": -0.10},     # 5a: 2 de forma 3
]
const CENA_MAPA_CAMPANHA := "res://scenes/campaign_map.tscn"
const CENA_CASA := "res://scenes/training.tscn"
const CENA_BATALHA := "res://scenes/battle.tscn"
const CENA_CONCLUSAO := "res://scenes/campaign_ending.tscn"
const ARQUIVO_SAVE := "user://gladia_save.cfg"

var campanha_ativa := false
var batalhas_concluidas := 0
var adversarios_campanha: Array[CreatureResource] = []
var encontros_campanha: Array = []
var destino_mapa_campanha := ""
@export_range(-1, 2147483647, 1) var seed_mapa_debug: int = -1
var _rng_mapa := RandomNumberGenerator.new()
var _mapas_disponiveis: Array[Dictionary] = []
var _mapas_deck_chaves: Array[String] = []
var _ultima_variacao_mapa: Dictionary = {}

func iniciar_campanha() -> void:
	campanha_ativa = true
	batalhas_concluidas = 0
	destino_mapa_campanha = ""
	adversarios_campanha.clear()
	encontros_campanha.clear()
	if creature_escolhida == null:
		push_error("Não é possível iniciar a campanha sem uma criatura escolhida.")
		return

	_gerar_encontros_campanha()
	if encontros_campanha.size() != TOTAL_BATALHAS_CAMPANHA:
		push_error("Nao foi possivel preparar todos os encontros da campanha.")

func _gerar_encontros_campanha() -> void:
	var time_jogador: Array[CreatureResource] = []
	time_jogador.assign(mandinhos)
	if time_jogador.is_empty() and creature_escolhida != null:
		time_jogador.append(creature_escolhida)
	var nomes_jogador := PackedStringArray()
	for criatura: CreatureResource in time_jogador:
		if criatura != null:
			nomes_jogador.append(criatura.creature_name)
	var nomes_ja_usados := PackedStringArray()
	var catalogo: Array[CreatureResource] = CREATURE_CATALOG.todos()

	for plano: Dictionary in PLANO_BATALHAS:
		var encontro: Array[CreatureResource] = []
		var nomes_do_encontro := PackedStringArray()
		var bonus: float = float(plano.get("bonus_status", 0.0))
		for forma in plano.get("formas", []):
			var candidatas: Array[CreatureResource] = []
			for criatura: CreatureResource in catalogo:
				if criatura != null and criatura.creature_form == int(forma):
					candidatas.append(criatura)
			var preferidas: Array[CreatureResource] = []
			for candidata: CreatureResource in candidatas:
				if candidata.creature_name not in nomes_jogador and candidata.creature_name not in nomes_ja_usados and candidata.creature_name not in nomes_do_encontro:
					preferidas.append(candidata)
			if preferidas.is_empty():
				for candidata: CreatureResource in candidatas:
					if candidata.creature_name not in nomes_jogador and candidata.creature_name not in nomes_do_encontro:
						preferidas.append(candidata)
			if preferidas.is_empty():
				for candidata: CreatureResource in candidatas:
					if candidata.creature_name not in nomes_do_encontro:
						preferidas.append(candidata)
			if preferidas.is_empty():
				preferidas = candidatas
			if preferidas.is_empty():
				push_warning("Nenhuma criatura da forma %d encontrada para a campanha." % int(forma))
				continue
			var base: CreatureResource = preferidas.pick_random()
			var preparada := aplicar_bonus_evolucao(escalar_atributos(base, bonus))
			if preparada != null:
				encontro.append(preparada)
				nomes_do_encontro.append(base.creature_name)
				nomes_ja_usados.append(base.creature_name)
		if not encontro.is_empty():
			encontros_campanha.append(encontro)
			adversarios_campanha.append(encontro[0])

func obter_encontro_campanha(indice: int = -1) -> Array[CreatureResource]:
	var indice_encontro := batalhas_concluidas if indice < 0 else indice
	var copia: Array[CreatureResource] = []
	if indice_encontro < 0 or indice_encontro >= encontros_campanha.size():
		return copia
	var encontro: Array = encontros_campanha[indice_encontro]
	for criatura in encontro:
		if criatura is CreatureResource:
			copia.append((criatura as CreatureResource).duplicate(true) as CreatureResource)
	return copia

func obter_adversario_campanha() -> CreatureResource:
	if not campanha_ativa or batalhas_concluidas < 0 or batalhas_concluidas >= TOTAL_BATALHAS_CAMPANHA:
		return null
	if batalhas_concluidas >= encontros_campanha.size() or encontros_campanha[batalhas_concluidas].is_empty():
		return null
	return adversarios_campanha[batalhas_concluidas]

## Plano da batalha atual da campanha, ou {} fora dela (a batalha usa entao as regras antigas).
func plano_batalha_atual() -> Dictionary:
	if not campanha_ativa or batalhas_concluidas < 0 or batalhas_concluidas >= PLANO_BATALHAS.size():
		return {}
	return PLANO_BATALHAS[batalhas_concluidas] as Dictionary

## Copia do mandinho com os atributos ajustados por `bonus_percentual` (0.15 = +15%, -0.10 = -10%).
func escalar_atributos(dados: CreatureResource, bonus_percentual: float) -> CreatureResource:
	if dados == null:
		return null
	var resultado := dados.duplicate(true) as CreatureResource
	resultado.creature_max_hp = maxi(1, _aplicar_bonus_percentual(resultado.creature_max_hp, bonus_percentual))
	resultado.creature_attack = _aplicar_bonus_percentual(resultado.creature_attack, bonus_percentual)
	resultado.creature_defense = _aplicar_bonus_percentual(resultado.creature_defense, bonus_percentual)
	resultado.creature_speed = _aplicar_bonus_percentual(resultado.creature_speed, bonus_percentual)
	resultado.creature_luck = _aplicar_bonus_percentual(resultado.creature_luck, bonus_percentual)
	resultado.creature_current_hp = clampi(resultado.creature_current_hp, 0, resultado.creature_max_hp)
	return resultado

func registrar_vitoria_campanha() -> void:
	if campanha_ativa and batalhas_concluidas < TOTAL_BATALHAS_CAMPANHA:
		batalhas_concluidas += 1

func abrir_mapa_campanha(destino: String) -> void:
	if not campanha_ativa or destino not in ["battle", "house", "ending"]:
		return
	destino_mapa_campanha = destino
	get_tree().change_scene_to_file(CENA_MAPA_CAMPANHA)

func continuar_do_mapa_campanha() -> void:
	var destino := destino_mapa_campanha
	destino_mapa_campanha = ""
	match destino:
		"battle":
			if campanha_ativa and batalhas_concluidas < TOTAL_BATALHAS_CAMPANHA and obter_adversario_campanha() != null:
				get_tree().change_scene_to_file(CENA_BATALHA)
			else:
				get_tree().change_scene_to_file(CENA_CASA)
		"house":
			get_tree().change_scene_to_file(CENA_CASA)
		"ending":
			if campanha_ativa and batalhas_concluidas >= TOTAL_BATALHAS_CAMPANHA:
				get_tree().change_scene_to_file(CENA_CONCLUSAO)
			else:
				get_tree().change_scene_to_file(CENA_CASA)
		_:
			get_tree().change_scene_to_file(CENA_CASA)
func adicionar_item(card: CardResource) -> void:
	inventario_itens.append(card)

## Acha o ItemResource cujo item_name bate com o nome da carta de item
## (mesmo padrão de mobilia_da_carta). Retorna null se não houver.
func item_da_carta(card: CardResource) -> ItemResource:
	if card == null:
		return null
	var nome_carta := _normalizar_nome(card.card_name)
	if nome_carta == "":
		return null
	for item in SHOP_RESOURCE_CATALOG.itens():
		if item != null and _normalizar_nome(item.item_name) == nome_carta:
			return item
	return null

func mobilia_da_carta(card: CardResource) -> mobiliaRS:
	if card == null:
		return null
	if card.mobilia_resource != null:
		return card.mobilia_resource
	var nome_carta := card.card_name.strip_edges().to_lower()
	if nome_carta == "":
		return null
	for m in SHOP_RESOURCE_CATALOG.mobilias():
		if m != null and m.nome.strip_edges().to_lower() == nome_carta:
			return m
	return null

func adicionar_mobilia(card: CardResource) -> bool:
	var m := mobilia_da_carta(card)
	if m == null:
		push_error("Nenhum mobiliaRS encontrado para a carta '%s'." % (card.card_name if card else "null"))
		return false
	inventario.append(m)
	salvar_estado()
	return true

func vender_mobilia(m: mobiliaRS) -> bool:
	if m == null or not inventario.has(m):
		return false
	inventario.erase(m)
	dinheiro += maxi(m.preco_venda, 0)
	salvar_estado()
	return true

func bonus_mobilias() -> Dictionary:
	var total := {"vida": 0.0, "ataque": 0.0, "defesa": 0.0, "velocidade": 0.0, "cooldown": 0.0}
	for variante in mobilias_colocadas.values():
		var m := variante as mobiliaRS
		if m == null:
			continue
		total["vida"] += m.bonus_vida_percentual
		total["ataque"] += m.bonus_ataque_percentual
		total["defesa"] += m.bonus_defesa_percentual
		total["velocidade"] += m.bonus_velocidade_percentual
		total["cooldown"] += m.reducao_cooldown_percentual
	for chave in total:
		total[chave] = minf(float(total[chave]), 0.75 if chave == "cooldown" else 3.0)
	return total

func aplicar_bonus_mobilias(dados: CreatureResource) -> CreatureResource:
	if dados == null:
		return null
	var resultado := aplicar_bonus_evolucao(dados)
	var bonus := bonus_mobilias()
	resultado.creature_max_hp = maxi(1, _aplicar_bonus_percentual(resultado.creature_max_hp, bonus["vida"]))
	resultado.creature_attack = _aplicar_bonus_percentual(resultado.creature_attack, bonus["ataque"])
	resultado.creature_defense = _aplicar_bonus_percentual(resultado.creature_defense, bonus["defesa"])
	resultado.creature_speed = _aplicar_bonus_percentual(resultado.creature_speed, bonus["velocidade"])
	resultado.reducao_cooldown_mobilias = float(bonus["cooldown"])
	resultado.creature_current_hp = mini(resultado.creature_current_hp, resultado.creature_max_hp)
	return resultado

## Cooldown efetivo comum a combate e interface; nao altera o AttackBase compartilhado.
func cooldown_ataque_com_modificadores(dados: CreatureResource, cooldown_base: float) -> float:
	if dados == null:
		return maxf(cooldown_base, 0.05)
	var reducao_mobilia := clampf(float(bonus_mobilias()["cooldown"]), 0.0, 0.75)
	var reducao_treino := clampf(dados.reducao_cooldown_treinada, 0.0, 0.75)
	return maxf(cooldown_base * (1.0 - reducao_mobilia) * (1.0 - reducao_treino), 0.05)

## Cria uma copia com os bonus da forma atual, sem alterar os atributos treinados.
func aplicar_bonus_evolucao(dados: CreatureResource) -> CreatureResource:
	if dados == null:
		return null
	var resultado := dados.duplicate(true) as CreatureResource
	var multiplicador := dados.multiplicador_evolucao()
	resultado.creature_max_hp = maxi(1, roundi(dados.creature_max_hp * multiplicador))
	resultado.creature_attack = roundi(dados.creature_attack * multiplicador)
	resultado.creature_defense = roundi(dados.creature_defense * multiplicador)
	resultado.creature_speed = roundi(dados.creature_speed * multiplicador)
	resultado.creature_luck = roundi(dados.creature_luck * multiplicador)
	resultado.creature_current_hp = mini(dados.creature_current_hp, resultado.creature_max_hp)
	return resultado

func evoluir_mandinho(indice: int) -> Dictionary:
	if indice < 0 or indice >= mandinhos.size():
		return {}
	var criatura: CreatureResource = mandinhos[indice]
	var alvo := criatura.proxima_forma_evolutiva()
	if alvo == null:
		return {}
	var antes := criatura.duplicate(true) as CreatureResource
	criatura.aplicar_identidade_da_forma(alvo)
	criatura.hp_changed.emit()
	salvar_estado()
	return {"antes": antes, "depois": alvo, "criatura": criatura}

func _aplicar_bonus_percentual(valor: int, percentual: float) -> int:
	if valor <= 0:
		return maxi(0, valor)
	var valor_ajustado := roundi(valor * (1.0 + percentual))
	if percentual > 0.0:
		return maxi(valor + 1, valor_ajustado)
	return maxi(1, valor_ajustado)

func registrar_atividade_do_dia(indice_criatura: int, atividade: String) -> bool:
	if indice_criatura < 0 or indice_criatura >= mandinhos.size() or atividade.is_empty() or dia_atual >= 5:
		return false
	for indice in atividades_do_dia:
		if int(indice) == indice_criatura or atividade == "Trabalhar":
			continue
		var outra_atividade := str(atividades_do_dia[indice])
		if outra_atividade == atividade:
			return false
	atividades_do_dia[indice_criatura] = atividade
	return true

func passar_dia() -> Dictionary:
	if dia_atual >= 5 or (mandinhos.is_empty() and creature_escolhida == null):
		return {"ok": false, "erro": "Não há dia disponível para avançar."}
	if ultimo_dia_pago == dia_atual:
		return {"ok": false, "erro": "Este dia já foi processado."}
	var trabalhadoras := 0
	var resultados_treino: Dictionary = {}
	var criaturas_do_dia: Array[CreatureResource] = mandinhos.duplicate()
	if criaturas_do_dia.is_empty():
		criaturas_do_dia.append(creature_escolhida)
	for indice in range(criaturas_do_dia.size()):
		var atividade := str(atividades_do_dia.get(indice, ""))
		if atividade.is_empty():
			resultados_treino[indice] = {"atividade": "descanso"}
			continue
		if atividade == "Trabalhar":
			trabalhadoras += 1
			resultados_treino[indice] = {"atividade": "trabalho"}
			continue
		var slot := _mobilia_para_atividade(atividade)
		if slot != null and not slot.obter_atributos_treino().is_empty():
			var q := _sortear_qualidade(slot)
			var ganhos: Array[Dictionary] = []
			for atributo in slot.obter_atributos_treino():
				if atributo == "Cooldown":
					var antes_cd := criaturas_do_dia[indice].reducao_cooldown_treinada
					var escala_qualidade := float(q["bonus"]) / 0.1
					var ganho_cd := slot.reducao_cooldown_treino_percentual * escala_qualidade
					criaturas_do_dia[indice].reducao_cooldown_treinada = minf(0.75, antes_cd + ganho_cd)
					var depois_cd := criaturas_do_dia[indice].reducao_cooldown_treinada
					ganhos.append({"atributo": atributo, "antes": antes_cd, "depois": depois_cd, "percentual": true})
					_atualizar_registro_treino("%s · COOLDOWN" % criaturas_do_dia[indice].creature_name, antes_cd, depois_cd)
					continue
				var prop: String = STAT_POR_ATRIBUTO.get(atributo, "")
				if prop.is_empty():
					continue
				var antes: int = int(criaturas_do_dia[indice].get(prop))
				var depois := antes + maxi(roundi(antes * float(q["bonus"])), 1)
				criaturas_do_dia[indice].set(prop, depois)
				ganhos.append({"atributo": atributo, "antes": antes, "depois": depois})
				_atualizar_registro_treino("%s · %s" % [criaturas_do_dia[indice].creature_name, atributo], antes, depois)
				if atributo == "Vida":
					criaturas_do_dia[indice].creature_current_hp = mini(criaturas_do_dia[indice].creature_current_hp, criaturas_do_dia[indice].creature_max_hp)
			if not ganhos.is_empty():
				resultados_treino[indice] = {"atividade": "treino", "qualidade": str(q["nome"]), "atributos": ganhos}
			criaturas_do_dia[indice].hp_changed.emit()
	var recompensa: int = trabalhadoras * 50
	ultimo_dia_pago = dia_atual
	dia_atual += 1
	dias_restantes = maxi(0, 5 - dia_atual)
	atividades_do_dia.clear()
	if recompensa > 0:
		adicionar_dinheiro(recompensa)
	salvar_estado()
	return {"ok": true, "recompensa": recompensa, "dias_restantes": dias_restantes, "resultados_treino": resultados_treino}

func _mobilia_para_atividade(id_atividade: String) -> mobiliaRS:
	for chave in mobilias_colocadas:
		if String(chave) == id_atividade:
			return mobilias_colocadas[chave] as mobiliaRS
	return null

func _atualizar_registro_treino(chave: String, antes: Variant, depois: Variant) -> void:
	var registro: Dictionary = ciclo.get(chave, {"antes": antes, "depois": antes, "treinos": 0})
	registro["depois"] = depois
	registro["treinos"] = int(registro.get("treinos", 0)) + 1
	ciclo[chave] = registro

# ===================== MANDINHOS =====================
const MAX_MANDINHOS := 2
const TROCAS_ACENTOS := {
	"ç": "c", "á": "a", "à": "a", "ã": "a", "â": "a", "é": "e", "ê": "e",
	"í": "i", "ó": "o", "õ": "o", "ô": "o", "ú": "u",
}

# Até MAX_MANDINHOS mandinhos possuídos. itens_equipados usa o mesmo índice:
# itens_equipados[i] é o item do mandinho mandinhos[i] (ou null).
var mandinhos: Array[CreatureResource] = []
var itens_equipados: Array[CardResource] = [null, null]

func mandinhos_cheio() -> bool:
	return mandinhos.size() >= MAX_MANDINHOS

## Começa uma nova run com este mandinho como único possuído.
func definir_mandinho_inicial(dados: CreatureResource) -> void:
	for i in itens_equipados.size():
		desequipar_item(i)   # itens de uma run anterior voltam ao inventário
	creature_escolhida = dados
	if dados != null and dados.evolution_base_path.is_empty():
		dados.evolution_base_path = dados.resource_path
	mandinhos.clear()
	mandinhos.append(dados)

func _normalizar_nome(texto: String) -> String:
	var t := texto.strip_edges().to_lower()
	for k in TROCAS_ACENTOS:
		t = t.replace(k, TROCAS_ACENTOS[k])
	return t

func texto_sem_acentos(texto: String) -> String:
	var pares: Dictionary = {225: 97, 224: 97, 226: 97, 227: 97, 228: 97, 233: 101, 232: 101, 234: 101, 235: 101, 237: 105, 236: 105, 238: 105, 239: 105, 243: 111, 242: 111, 244: 111, 245: 111, 246: 111, 250: 117, 249: 117, 251: 117, 252: 117, 231: 99, 193: 65, 192: 65, 194: 65, 195: 65, 196: 65, 201: 69, 200: 69, 202: 69, 203: 69, 205: 73, 204: 73, 206: 73, 207: 73, 211: 79, 210: 79, 212: 79, 213: 79, 214: 79, 218: 85, 217: 85, 219: 85, 220: 85, 199: 67}
	for codigo in pares:
		texto = texto.replace(String.chr(int(codigo)), String.chr(int(pares[codigo])))
	texto = texto.replace("->", String.chr(8594)).replace("$", " DINHEIRO ")
	texto = texto.replace(String.chr(8592), " / ").replace(String.chr(183), ":").to_upper()
	var texto_fonte := ""
	for caractere in texto:
		var codigo: int = caractere.unicode_at(0)
		var permitido := (codigo >= 65 and codigo <= 90) or (codigo >= 48 and codigo <= 57) or codigo in [10, 13, 32, 37, 40, 41, 43, 44, 45, 46, 47, 58, 63, 8594]
		if permitido:
			texto_fonte += caractere
	return texto_fonte

## Converte uma carta de mandinho em uma CÓPIA do CreatureResource correspondente
## (cada mandinho possuído treina e evolui de forma independente).
## Procura primeiro pelo nome do arquivo ("MIÇANGA" -> Micanga.tres) e depois
## pelo creature_name dentro do resource. Retorna null se nada combinar.
func mandinho_da_carta(card: CardResource) -> CreatureResource:
	if card == null:
		return null
	var nome := _normalizar_nome(card.card_name)
	if nome == "":
		return null
	for c in CREATURE_CATALOG.todos():
		if c != null and _normalizar_nome(c.resource_path.get_file().get_basename()) == nome:
			var copia := c.duplicate(true) as CreatureResource
			copia.evolution_base_path = c.resource_path
			return copia
	for c in CREATURE_CATALOG.todos():
		if c != null and _normalizar_nome(c.creature_name) == nome:
			var copia := c.duplicate(true) as CreatureResource
			copia.evolution_base_path = c.resource_path
			return copia
	return null

## Adiciona o mandinho da carta. Se já houver MAX_MANDINHOS, é preciso informar
## indice_substituir: esse mandinho é descartado e o novo ocupa o lugar dele
## (o item equipado nele volta ao inventário).
## Retorna false, sem alterar nada, se não puder adicionar.
func adicionar_mandinho(card: CardResource, indice_substituir: int = -1) -> bool:
	var m := mandinho_da_carta(card)
	if m == null:
		push_error("Nenhum CreatureResource encontrado para a carta '%s'." % (card.card_name if card else "null"))
		return false
	if not mandinhos_cheio():
		m.evolution_base_path = m.resource_path
		mandinhos.append(m)
		return true
	if indice_substituir < 0 or indice_substituir >= mandinhos.size():
		return false
	var antigo := mandinhos[indice_substituir]
	m.evolution_base_path = m.resource_path
	desequipar_item(indice_substituir)
	mandinhos[indice_substituir] = m
	if creature_escolhida == antigo:
		creature_escolhida = m
	return true

## Move um item do inventário de itens para o mandinho do índice dado
## (1 item por mandinho; o item que estava lá volta ao inventário).
func equipar_item(indice: int, item: CardResource) -> bool:
	if indice < 0 or indice >= mandinhos.size() or item == null:
		return false
	if not (item in inventario_itens):
		return false
	desequipar_item(indice)
	inventario_itens.erase(item)
	itens_equipados[indice] = item
	itens_equipados_changed.emit(indice)
	return true

func desequipar_item(indice: int) -> void:
	if indice < 0 or indice >= itens_equipados.size():
		return
	var atual := itens_equipados[indice]
	if atual != null:
		inventario_itens.append(atual)
		itens_equipados[indice] = null
		itens_equipados_changed.emit(indice)
# =====================================================

const QUALIDADES := [
	{"nome": "ruim", "bonus": 0.10},
	{"nome": "bom", "bonus": 0.20},
	{"nome": "excelente", "bonus": 0.25},
]

const STAT_POR_ATRIBUTO := {
	"Força": "creature_attack",
	"Defesa": "creature_defense",
	"Vida": "creature_max_hp",
	"Velocidade": "creature_speed",
	"Sorte": "creature_luck",
}

func _ready() -> void:
	if seed_mapa_debug >= 0:
		_rng_mapa.seed = seed_mapa_debug
	else:
		_rng_mapa.randomize()
	_carregar_estado()

## Define uma seed fixa para reproduzir a mesma sequencia de mapas durante depuracao.
func definir_seed_mapa(seed: int) -> void:
	seed_mapa_debug = seed
	if seed >= 0:
		_rng_mapa.seed = seed
	else:
		_rng_mapa.randomize()
	_mapas_disponiveis.clear()
	_mapas_deck_chaves.clear()
	_ultima_variacao_mapa.clear()

## Percorre as arenas em uma ordem aleatoria, com seed reproduzivel para depuracao.
func sortear_variacao_mapa(chaves_mapa: Array) -> Dictionary:
	var chaves: Array[String] = []
	for chave in chaves_mapa:
		chaves.append(str(chave))
	if chaves != _mapas_deck_chaves:
		_mapas_deck_chaves = chaves.duplicate()
		_mapas_disponiveis.clear()
		_ultima_variacao_mapa.clear()
	if _mapas_disponiveis.is_empty():
		for chave in _mapas_deck_chaves:
			_mapas_disponiveis.append({"mapa": chave})
		for indice in range(_mapas_disponiveis.size() - 1, 0, -1):
			var troca := _rng_mapa.randi_range(0, indice)
			var temporario: Dictionary = _mapas_disponiveis[indice]
			_mapas_disponiveis[indice] = _mapas_disponiveis[troca]
			_mapas_disponiveis[troca] = temporario
		var ultimo_indice := _mapas_disponiveis.size() - 1
		if ultimo_indice > 0 and _mapas_disponiveis[ultimo_indice] == _ultima_variacao_mapa:
			var indice_diferente := _rng_mapa.randi_range(0, ultimo_indice - 1)
			var temporario: Dictionary = _mapas_disponiveis[ultimo_indice]
			_mapas_disponiveis[ultimo_indice] = _mapas_disponiveis[indice_diferente]
			_mapas_disponiveis[indice_diferente] = temporario
	var resultado: Dictionary = _mapas_disponiveis.pop_back()
	_ultima_variacao_mapa = resultado.duplicate()
	return resultado

func salvar_estado() -> void:
	var save := ConfigFile.new()
	save.set_value("jogo", "dinheiro", dinheiro)
	save.set_value("jogo", "dia_atual", dia_atual)
	save.set_value("jogo", "ultimo_dia_pago", ultimo_dia_pago)
	var criaturas_salvas: Array[Dictionary] = []
	for criatura in mandinhos:
		if criatura == null:
			continue
		var caminho_base := criatura.evolution_base_path if not criatura.evolution_base_path.is_empty() else criatura.resource_path
		criaturas_salvas.append({
			"base_path": caminho_base,
			"visual_path": criatura.evolution_visual_path,
			"nome": criatura.creature_name,
			"forma": criatura.creature_form,
			"hp_max": criatura.creature_max_hp,
			"ataque": criatura.creature_attack,
			"defesa": criatura.creature_defense,
			"velocidade": criatura.creature_speed,
			"sorte": criatura.creature_luck,
			"hp_atual": criatura.creature_current_hp,
			"cooldown_treinado": criatura.reducao_cooldown_treinada,
		})
	save.set_value("jogo", "mandinhos", criaturas_salvas)
	var colocadas := {}
	for chave in mobilias_colocadas:
		var m := mobilias_colocadas[chave] as mobiliaRS
		if m != null:
			colocadas[str(chave)] = _caminho_mobilia_salvavel(m)
	save.set_value("mobilias", "colocadas", colocadas)
	var itens: Array[String] = []
	for m in inventario:
		if m != null:
			itens.append(_caminho_mobilia_salvavel(m))
	save.set_value("mobilias", "inventario", itens)
	var resultado_save := save.save(ARQUIVO_SAVE)
	if resultado_save != OK:
		push_error("Falha ao salvar o estado do jogo (%s)." % error_string(resultado_save))

func _caminho_mobilia_salvavel(m: mobiliaRS) -> String:
	if m.resource_path.is_empty() and m.id == MOBILIA_INICIAL.id:
		return MOBILIA_INICIAL.resource_path
	return m.resource_path

func _carregar_estado() -> void:
	var save := ConfigFile.new()
	if save.load(ARQUIVO_SAVE) != OK:
		return
	mobilias_colocadas.clear()
	inventario.clear()
	dinheiro = int(save.get_value("jogo", "dinheiro", dinheiro))
	dia_atual = clampi(int(save.get_value("jogo", "dia_atual", dia_atual)), 0, 5)
	dias_restantes = 5 - dia_atual
	ultimo_dia_pago = int(save.get_value("jogo", "ultimo_dia_pago", ultimo_dia_pago))
	mandinhos.clear()
	var criaturas_salvas: Array = save.get_value("jogo", "mandinhos", [])
	for dados_salvos in criaturas_salvas:
		if not dados_salvos is Dictionary:
			continue
		var caminho_base := str(dados_salvos.get("base_path", ""))
		var base: CreatureResource = null
		if not caminho_base.is_empty():
			base = load(caminho_base) as CreatureResource
		if base == null:
			continue
		var criatura := base.duplicate(true) as CreatureResource
		criatura.evolution_base_path = caminho_base
		criatura.creature_max_hp = int(dados_salvos.get("hp_max", criatura.creature_max_hp))
		criatura.creature_attack = int(dados_salvos.get("ataque", criatura.creature_attack))
		criatura.creature_defense = int(dados_salvos.get("defesa", criatura.creature_defense))
		criatura.creature_speed = int(dados_salvos.get("velocidade", criatura.creature_speed))
		criatura.creature_luck = int(dados_salvos.get("sorte", criatura.creature_luck))
		criatura.creature_current_hp = int(dados_salvos.get("hp_atual", criatura.creature_max_hp))
		criatura.reducao_cooldown_treinada = clampf(float(dados_salvos.get("cooldown_treinado", criatura.reducao_cooldown_treinada)), 0.0, 0.75)
		var caminho_visual := str(dados_salvos.get("visual_path", ""))
		var visual: CreatureResource = null
		if not caminho_visual.is_empty():
			visual = load(caminho_visual) as CreatureResource
		if visual != null:
			criatura.aplicar_identidade_da_forma(visual)
		criatura.creature_name = str(dados_salvos.get("nome", criatura.creature_name))
		criatura.creature_form = int(dados_salvos.get("forma", criatura.creature_form))
		mandinhos.append(criatura)
	if not mandinhos.is_empty():
		creature_escolhida = mandinhos[0]
	var colocadas: Dictionary = save.get_value("mobilias", "colocadas", {})
	for chave in colocadas:
		var m := load(str(colocadas[chave])) as mobiliaRS
		if m != null:
			mobilias_colocadas[str(chave)] = m
	var itens: Array = save.get_value("mobilias", "inventario", [])
	for caminho in itens:
		var m := load(str(caminho)) as mobiliaRS
		if m != null:
			inventario.append(m)

func limpar_save() -> void:
	var dir := DirAccess.open("user://")
	if dir != null and dir.file_exists("gladia_save.cfg"):
		dir.remove("gladia_save.cfg")

func adicionar_dinheiro(recompensa_dinheiro: int):
	dinheiro += recompensa_dinheiro
	salvar_estado()

func _sortear_qualidade(m: mobiliaRS) -> Dictionary:
	var pesos := [m.chance_ruim, m.chance_bom, m.chance_excelente]
	var total := 0
	for p in pesos:
		total += p
	if total <= 0:
		return QUALIDADES[0]

	var r := randi_range(1, total)
	var acumulado := 0
	for i in QUALIDADES.size():
		acumulado += pesos[i]
		if r <= acumulado:
			return QUALIDADES[i]
	return QUALIDADES[0]

## dados: mandinho que vai treinar (se omitido, o creature_escolhida).
func treinar(atributo: String, mobilia: mobiliaRS, criatura_em_cena: Resource = null, dados: CreatureResource = null) -> Dictionary:
	var prop: String = STAT_POR_ATRIBUTO.get(atributo, "")
	var treinado: CreatureResource = dados if dados != null else creature_escolhida
	if dias_restantes <= 0 or prop == "" or treinado == null or mobilia == null:
		return {}
	var atual = treinado.get(prop)
	if atual == null:
		push_warning("CreatureResource não tem a variável '%s'" % prop)
		return {}

	var q := _sortear_qualidade(mobilia)
	var novo
	if atual is int:
		novo = atual + maxi(roundi(atual * q["bonus"]), 1)
	else:
		novo = atual * (1.0 + q["bonus"])

	treinado.set(prop, novo)
	if criatura_em_cena != null:
		criatura_em_cena.set(prop, novo)

	if atributo == "Vida":
		# Aumentar o teto de vida não cura a criatura.
		treinado.creature_current_hp = mini(treinado.creature_current_hp, treinado.creature_max_hp)
		treinado.hp_changed.emit()
		if criatura_em_cena is CreatureResource:
			var dados_cena := criatura_em_cena as CreatureResource
			dados_cena.creature_current_hp = mini(dados_cena.creature_current_hp, dados_cena.creature_max_hp)
			dados_cena.hp_changed.emit()
	# Com mais de um mandinho, o resumo separa os ganhos de cada um.
	var chave := atributo
	var indice := mandinhos.find(treinado)
	if mandinhos.size() > 1 and indice >= 0:
		var nome: String = treinado.creature_name
		if mandinhos[0].creature_name == mandinhos[1].creature_name:
			nome += " %d" % (indice + 1)
		chave = "%s · %s" % [nome, atributo]
	var reg: Dictionary = ciclo.get(chave, {"antes": atual, "depois": atual, "treinos": 0})
	reg["depois"] = novo
	reg["treinos"] += 1
	ciclo[chave] = reg
	dias_restantes -= 1	
	return {"qualidade": q["nome"], "bonus": q["bonus"], "antes": atual, "depois": novo}

func novo_ciclo() -> void:
	dias_restantes = 5
	ciclo.clear()
	dia_atual = 0
	ultimo_dia_pago = -1
	atividades_do_dia.clear()
	salvar_estado()

## Zera tudo o que é progressão da partida (volta ao estado de um jogo novo).
func resetar() -> void:
	dias_restantes = 5
	dia_atual = 0
	ultimo_dia_pago = -1
	atividades_do_dia.clear()
	dinheiro = 100
	ciclo.clear()
	ultimo_adversario = ""

	creature_escolhida = null
	mandinhos.clear()
	itens_equipados.clear()
	itens_equipados.resize(MAX_MANDINHOS)   # volta a ter os espaços vazios (null)

	inventario.clear()
	inventario_itens.clear()
	mobilias_colocadas.clear()
	var movel_inicial := MOBILIA_INICIAL.duplicate(true) as mobiliaRS
	if movel_inicial != null:
		inventario.append(movel_inicial)
	limpar_save()

	treinamento = false
	tutorial_pendente = false
	tutorial_casa_pendente = false
	tutorial_jornada_ativa = false
	tutorial_colocacao_movel_pendente = false
	tutorial_primeiro_movel = movel_inicial
	mapa_escolhido = ""
	campanha_ativa = false
	batalhas_concluidas = 0
	adversarios_campanha.clear()
	encontros_campanha.clear()
	destino_mapa_campanha = ""
