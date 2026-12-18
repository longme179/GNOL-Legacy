extends SceneTree
## Headless QA Suite for v4.11.0 — Verifies all 16 Pixelbolt-rendered animated VFX & projectile sheets
## in assets/v4_fx/ and all 76+ zero-overlap SfxBankV4 profiles.

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL [v4.11.0 QA]: ", msg)


func _init() -> void:
	# 1. Verify all 10 Pixelbolt Animated VFX sheets exist & are unique
	var seen: Dictionary = {}
	for k: Variant in AnimatedFx2D.FX_PATHS.keys():
		var p: String = str(AnimatedFx2D.FX_PATHS[k])
		_assert(ResourceLoader.exists(p), "Pixelbolt VFX exists: %s" % p)
		_assert(not seen.has(p), "No duplicate VFX path: %s" % p)
		seen[p] = str(k)
	_assert(AnimatedFx2D.FX_PATHS.size() == 10, "AnimatedFx2D registers 10 Pixelbolt VFX sheets")

	# 2. Verify all 14 Pixelbolt Animated Projectile sheets exist & are unique
	for k2: Variant in Projectile2D.PROJ_PATHS.keys():
		var p2: String = str(Projectile2D.PROJ_PATHS[k2])
		_assert(ResourceLoader.exists(p2), "Pixelbolt projectile exists: %s" % p2)
		_assert(not seen.has(p2), "No duplicate projectile path: %s" % p2)
		seen[p2] = str(k2)
	_assert(Projectile2D.PROJ_PATHS.size() == 14, "Projectile2D registers 14 Pixelbolt projectile sheets")

	# 2b. Verify 4 unique Ore Boulder sprites & 5 unique Challenge Shrine sprites (zero reuse)
	for bk: Variant in OreBoulderSystem.BOULDER_SPRITES.keys():
		var bp: String = str(OreBoulderSystem.BOULDER_SPRITES[bk])
		_assert(ResourceLoader.exists(bp), "Pixelbolt boulder sprite exists: %s" % bp)
		_assert(not seen.has(bp), "No duplicate boulder sprite: %s" % bp)
		seen[bp] = str(bk)
	_assert(OreBoulderSystem.BOULDER_SPRITES.size() == 4, "OreBoulderSystem registers 4 unique boulder sprites")
	for sdef: Dictionary in StructureManager2D.SHRINE_DEFS:
		var sp: String = str(sdef.get("sprite", ""))
		_assert(ResourceLoader.exists(sp), "Pixelbolt shrine sprite exists: %s" % sp)
		_assert(not seen.has(sp), "No duplicate shrine sprite: %s" % sp)
		seen[sp] = str(sdef["id"])
	_assert(StructureManager2D.SHRINE_DEFS.size() == 5, "StructureManager2D registers 5 unique shrine sprites")

	# 3. Verify 76+ unique SFX profiles in SfxBankV4 & valid PCM synthesis
	var profiles: Dictionary = SfxBankV4.PROFILES
	_assert(profiles.size() >= 76, "SfxBankV4 registers >= 76 unique SFX profiles (%d)" % profiles.size())
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4110
	var sig_seen: Dictionary = {}
	var ad_cls: GDScript = load("res://scripts/autoload/audio_director.gd") as GDScript
	for key: Variant in profiles.keys():
		var arr: Array = profiles[key] as Array
		var sig: String = str(arr)
		_assert(not sig_seen.has(sig), "Unique SFX profile params for %s" % str(key))
		sig_seen[sig] = str(key)
		var wav: AudioStreamWAV = ad_cls.call("synth", arr, rng) as AudioStreamWAV
		_assert(wav != null and wav.data.size() > 300, "Synthesized valid PCM WAV for %s" % str(key))

	print("QA [v4.11.0]: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
