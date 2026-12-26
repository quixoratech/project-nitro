extends RefCounted
# Minimal assertion helper. The older tests only printed numbers, so a regression was
# invisible unless somebody read the log. These record failures and hand back a
# process exit code, so a broken build actually fails.

var checks := 0
var fails := 0

func eq(name: String, got, want) -> void:
	checks += 1
	if got != want:
		fails += 1
		print("FAIL %s: got %s, wanted %s" % [name, str(got), str(want)])

func ok(name: String, cond: bool) -> void:
	eq(name, cond, true)

func near(name: String, got: float, want: float, tol := 0.001) -> void:
	checks += 1
	if absf(got - want) > tol:
		fails += 1
		print("FAIL %s: got %.4f, wanted %.4f +/- %.4f" % [name, got, want, tol])

func between(name: String, got: float, lo: float, hi: float) -> void:
	checks += 1
	if got < lo or got > hi:
		fails += 1
		print("FAIL %s: %.4f is outside [%.4f, %.4f]" % [name, got, lo, hi])

# Print the summary and return the exit code the run should use
func report(name: String) -> int:
	print("%s: %d checks, %d failed" % [name, checks, fails])
	return 0 if fails == 0 else 1
