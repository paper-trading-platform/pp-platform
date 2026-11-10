// Package config reads the smoke test's environment. A missing or empty
// variable fails at once, and the error names that variable.
package config

import (
	"fmt"
	"os"
)

type Config struct {
	BaseURL       string
	AdminEmail    string
	AdminPassword string
	Dataset       string
	Symbol        string
}

func FromEnv() (Config, error) {
	var cfg Config
	fields := []struct {
		name string
		dst  *string
	}{
		{"E2E_BASE_URL", &cfg.BaseURL},
		{"E2E_ADMIN_EMAIL", &cfg.AdminEmail},
		{"E2E_ADMIN_PASSWORD", &cfg.AdminPassword},
		{"E2E_DATASET", &cfg.Dataset},
		{"E2E_SYMBOL", &cfg.Symbol},
	}
	for _, f := range fields {
		v, ok := os.LookupEnv(f.name)
		if !ok || v == "" {
			return Config{}, fmt.Errorf("%s is not set", f.name)
		}
		*f.dst = v
	}
	return cfg, nil
}
