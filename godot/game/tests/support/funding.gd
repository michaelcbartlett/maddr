extends RefCounted
## Shops only stock modules and parts whose blueprints were discovered and funded.
## Tests about buying, selling or using them start from a profile that has everything funded.
static func fund_all(run: Node) -> void:
	for rule in run.unlocks.rules:
		var key: String = run.unlocks.key(rule.part, rule.id)
		if not run.unlocks.unlocked.has(key): run.unlocks.unlocked.append(key)
		if not run.unlocks.prefunded.has(key): run.unlocks.prefunded.append(key)
