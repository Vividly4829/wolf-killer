extends RefCounted
## Scale mob attacks once, before victim-specific resistance and network delivery.
## Player weapons, friendly fire and damage over time use their own rules.
const SCALE := 3.0

# A non-player finishing blow supersedes any earlier hunter's hit. Preserve
# the prior wound credit on survivors in case they later bleed out.
static func uncredited_hit(game: Node,victim: Node3D,amount: float) -> void:
	var prior: Variant=victim.get_meta("kill_peer",-1)
	victim.set_meta("kill_peer",0)
	if victim is IslandWolf:
		victim.set_meta("environmental_damage",true)
		victim.damage(amount)
		victim.remove_meta("environmental_damage")
	else:
		victim.damage(amount,false)
		if victim.dead and victim.is_in_group("wildlife"): game.wildlife_defeated(victim)
	if not victim.dead:
		if prior==-1: victim.remove_meta("kill_peer")
		else: victim.set_meta("kill_peer",prior)
