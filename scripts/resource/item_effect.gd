class_name ItemEffect
extends Resource
## Base de um efeito de item (usado em ItemResource.efeitos). Cada efeito sobrescreve só o gancho de que precisa.
##
## Efeitos com estado (ex.: "já usou o primeiro golpe") são DUPLICADOS por criatura
## a cada batalha (ver CreatureBattleTemplate.definir_efeitos), então guardar estado
## em variáveis comuns do efeito é seguro.

## Chamado na cópia do mandinho, antes de a batalha carregar os dados dele.
func modificar_atributos(_dados: CreatureResource) -> void:
	pass

## Recebe o cooldown do ataque básico e devolve o cooldown a usar.
func modificar_cooldown(cooldown: float) -> float:
	return cooldown

## Chamado no portador do item, antes de o golpe causar dano. Pode alterar ctx.dano.
func modificar_dano_causado(_ctx: HitContext) -> void:
	pass

## Chamado no portador do item, depois do dano aplicado.
## dano_aplicado é a vida que o alvo realmente perdeu.
func ao_causar_dano(_ctx: HitContext, _dano_aplicado: int) -> void:
	pass

## Chamado ao equipar o efeito na instancia de combate.
func ao_equipar(_criatura: CreatureBattleTemplate) -> void:
	pass

## Permite que itens alterem projeteis sem acoplar o combate a itens especificos.
func modificar_projetil(_projetil: AttackHitbox, _criatura: CreatureBattleTemplate) -> void:
	pass

## Atualizado somente enquanto a criatura esta ativa na batalha.
func processar_batalha(_delta: float, _criatura: CreatureBattleTemplate) -> void:
	pass

## Chamado uma vez quando a criatura morre.
func ao_morrer(_criatura: CreatureBattleTemplate) -> void:
	pass

## Chamado ao remover o efeito ou ao terminar a batalha.
func ao_remover(_criatura: CreatureBattleTemplate) -> void:
	pass

func ao_encerrar_batalha(_criatura: CreatureBattleTemplate) -> void:
	pass
