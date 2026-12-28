extends SceneTree

const ErrorLog := preload("res://tests/run_campaign_tests.gd").ErrorLog


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var errors := ErrorLog.new()
	OS.add_logger(errors)
	var failures: int = 0
	var checks: int = 0
	var cases: int = 0
	var script: Script = load("res://tests/test_trade.gd")
	if script and script.can_instantiate():
		var suite: RefCounted = script.new()
		for method: Dictionary in script.get_script_method_list():
			if not method.name.begins_with("test_"):
				continue
			cases += 1
			var prior: int = suite.failures + errors.errors
			var complete: Variant = suite.call(method.name)
			var ok: bool = complete == true and suite.checks > checks
			if not ok:
				failures += 1
				printerr("Incomplete or empty case: ", method.name)
			checks = suite.checks
			ok = ok and suite.failures + errors.errors == prior
			print("  ", "PASS" if ok else "FAIL", "  ", method.name)
		failures += suite.failures
	OS.remove_logger(errors)
	if cases == 0:
		failures += 1
	print("TOTAL  %d cases  %d checks  %d failures  %d errors" % [cases, checks, failures, errors.errors])
	quit(0 if failures + errors.errors == 0 else 1)
