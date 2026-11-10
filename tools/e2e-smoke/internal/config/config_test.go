package config

import "testing"

func TestFromEnvNamesTheMissingVariable(t *testing.T) {
	t.Setenv("E2E_BASE_URL", "http://localhost:1")
	t.Setenv("E2E_ADMIN_EMAIL", "admin@example.org")
	t.Setenv("E2E_ADMIN_PASSWORD", "correct-horse-battery")
	t.Setenv("E2E_DATASET", "binance-2026-01")
	t.Setenv("E2E_SYMBOL", "")

	_, err := FromEnv()
	if err == nil {
		t.Fatal("expected an error")
	}
	if got := err.Error(); !contains(got, "E2E_SYMBOL") {
		t.Fatalf("error %q does not name E2E_SYMBOL", got)
	}
}

func TestFromEnvReadsAll(t *testing.T) {
	t.Setenv("E2E_BASE_URL", "http://localhost:8080")
	t.Setenv("E2E_ADMIN_EMAIL", "admin@example.org")
	t.Setenv("E2E_ADMIN_PASSWORD", "correct-horse-battery")
	t.Setenv("E2E_DATASET", "binance-2026-01")
	t.Setenv("E2E_SYMBOL", "BTCUSDT")

	cfg, err := FromEnv()
	if err != nil {
		t.Fatal(err)
	}
	if cfg.BaseURL != "http://localhost:8080" || cfg.Symbol != "BTCUSDT" || cfg.Dataset != "binance-2026-01" {
		t.Fatalf("cfg %+v", cfg)
	}
	if cfg.AdminEmail != "admin@example.org" || cfg.AdminPassword != "correct-horse-battery" {
		t.Fatal("admin credentials were not read")
	}
}

func contains(s, part string) bool {
	for i := 0; i+len(part) <= len(s); i++ {
		if s[i:i+len(part)] == part {
			return true
		}
	}
	return false
}
