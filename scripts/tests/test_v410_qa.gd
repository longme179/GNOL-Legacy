extends SceneTree
## Headless QA Suite for v4.10.0 — Verifies zero duplicate sprites across enemies/bosses/NPCs/POIs,
## all 23 new bespoke v4_sprites exist, and all 44+ SfxBankV4 profiles synthesize distinct PCM WAVs.

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL [v4.10.0 QA]: ", msg)


func _initialize() -> void:
	var gd: Node = root.get_node_or_null("GameData")
	_assert(gd != null, "GameData autoload present")
	var ad: Node = root.get_node_or_null("AudioDirector")
	_assert(ad != null, "AudioDirector autoload present")

	# 1. Verify zero sprite duplicates across Enemies, Bosses, NPCs & all point to v4_sprites
	if gd != null:
		for group_name: String in ["enemies_by_id", "bosses_by_id", "npcs_by_id"]:
			var tbl: Dictionary = gd.get(group_name) as Dictionary
			var seen: Dictionary = {}
			for k: Variant in tbl.keys():
				var sp: String = str((tbl[k] as Dictionary).get("sprite", ""))
				_assert(sp.contains("/v4_sprites/") and sp.ends_with(".png"), "%s.%s uses bespoke v4_sprites: %s" % [group_name, str(k), sp])
				_assert(ResourceLoader.exists(sp), "%s.%s sprite exists: %s" % [group_name, str(k), sp])
				_assert(not seen.has(sp), "No duplicate sprite in %s: %s" % [group_name, sp])
				seen[sp] = str(k)

	# 2. Verify all 6 Micro-POIs use unique bespoke sprites (zero chest reuse)
	var poi_seen: Dictionary = {}
	for pdef: Dictionary in MicroPoiManager2D.POI_DEFS:
		var sp: String = str(pdef.get("sprite", ""))
		_assert(sp.contains("v4_poi_") and sp.ends_with(".png"), "Micro-POI uses bespoke sprite: %s" % sp)
		_assert(ResourceLoader.exists(sp), "Micro-POI sprite exists: %s" % sp)
		_assert(not poi_seen.has(sp), "No duplicate Micro-POI sprite: %s" % sp)
		poi_seen[sp] = str(pdef["id"])

	# 3. Verify Summon Minion & Ember Stump bespoke assets
	_assert(ResourceLoader.exists("res://assets/v4_sprites/v4_summon_minion.png"), "v4_summon_minion.png exists")
	_assert(ResourceLoader.exists("res://assets/v4_sprites/v4_stump_ember.png"), "v4_stump_ember.png exists")

	# 4. Verify 44+ unique SFX profiles in SfxBankV4 & valid WAV synthesis
	var profiles: Dictionary = SfxBankV4.PROFILES
	_assert(profiles.size() >= 44, "SfxBankV4 registers >= 44 distinct SFX profiles (%d)" % profiles.size())
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4100
	var sig_seen: Dictionary = {}
	var ad_cls: GDScript = load("res://scripts/autoload/audio_director.gd") as GDScript
	for key: Variant in profiles.keys():
		var arr: Array = profiles[key] as Array
		var sig: String = str(arr)
		_assert(not sig_seen.has(sig), "Unique SFX profile params for %s" % str(key))
		sig_seen[sig] = str(key)
		var wav: AudioStreamWAV = ad_cls.call("synth", arr, rng) as AudioStreamWAV
		_assert(wav != null and wav.data.size() > 500, "Synthesized valid PCM WAV for %s" % str(key))

	print("QA [v4.10.0]: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
