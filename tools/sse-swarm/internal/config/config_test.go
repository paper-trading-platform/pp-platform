package config

import (
	"strings"
	"testing"
	"time"
)

func env(m map[string]string) func(string) string { return func(k string) string { return m[k] } }

func TestDefaults(t *testing.T) {
	c, err := Parse([]string{"--i-understand-this-writes-tickets"}, env(nil))
	if err != nil {
		t.Fatal(err)
	}
	if c.Connections != 5000 || c.RampPerSecond != 200 || c.Duration != 60*time.Second || c.ProbeRate != 20 {
		t.Fatalf("defaults: %+v", c)
	}
	if len(c.Symbols) != 1 || c.Symbols[0] != "SWARMPROBE" || c.KafkaTopic != "ticks" || c.JSON {
		t.Fatalf("defaults: %+v", c)
	}
}

func TestFlagsOverrideEnvAndEnvOverridesDefaults(t *testing.T) {
	e := env(map[string]string{"SWARM_CONNECTIONS": "100", "SWARM_RAMP": "50", "SWARM_SYMBOLS": "SWARMPROBE,SWARMPROBE2", "VALKEY_ADDR": "valkey:6379", "KAFKA_BROKERS": "k1:9092,k2:9092"})
	c, err := Parse(nil, e)
	if err != nil {
		t.Fatal(err)
	}
	if c.Connections != 100 || c.RampPerSecond != 50 || len(c.Symbols) != 2 || len(c.KafkaBrokers) != 2 || c.ValkeyAddr != "valkey:6379" {
		t.Fatalf("env: %+v", c)
	}
	c, err = Parse([]string{"-n", "7", "--ramp", "9", "--duration", "5s", "--json"}, e)
	if err != nil {
		t.Fatal(err)
	}
	if c.Connections != 7 || c.RampPerSecond != 9 || c.Duration != 5*time.Second || !c.JSON {
		t.Fatalf("flags: %+v", c)
	}
}

func TestThePasswordComesFromTheEnvironmentOnlyAndIsNotAFlag(t *testing.T) {
	c, err := Parse([]string{"--valkey-addr", "127.0.0.1:6379"}, env(map[string]string{"VALKEY_PASSWORD": "s3cret"}))
	if err != nil || c.ValkeyPassword != "s3cret" {
		t.Fatalf("got %+v %v", c, err)
	}
	if _, err := Parse([]string{"--valkey-password", "x"}, env(nil)); err == nil {
		t.Fatal("a password flag must not exist (it would show in the process list)")
	}
}

func TestSafetySwitch(t *testing.T) {
	tests := []struct {
		addr string
		ack  bool
		ok   bool
	}{
		{"127.0.0.1:6379", false, true},
		{"localhost:6379", false, true},
		{"[::1]:6379", false, true},
		{"127.5.5.5:6379", false, true},
		{"valkey:6379", false, true}, // a compose service name: one label, no dots
		{"10.0.0.7:6379", false, false},
		{"redis.example.com:6379", false, false},
		{"8.8.8.8:6379", true, true}, // the explicit flag allows anything
		{"redis.example.com:6379", true, true},
	}
	for _, tc := range tests {
		args := []string{"--valkey-addr", tc.addr}
		if tc.ack {
			args = append(args, "--i-understand-this-writes-tickets")
		}
		_, err := Parse(args, env(nil))
		if (err == nil) != tc.ok {
			t.Errorf("%s ack=%v: err = %v, want ok=%v", tc.addr, tc.ack, err, tc.ok)
		}
		if err != nil && !strings.Contains(err.Error(), "--i-understand-this-writes-tickets") {
			t.Errorf("the refusal must name the flag: %v", err)
		}
	}
}

func TestInvalidValuesAreRefusedAndTheMessageNeverHasThePassword(t *testing.T) {
	for _, args := range [][]string{
		{"-n", "0"}, {"--ramp", "0"}, {"--duration", "0s"}, {"--symbols", "lower"}, {"--symbols", ""}, {"--symbols", "BTCUSDT"}, {"--symbols", "SWARMPROBE,ETHUSDT"},
		{"--probe-rate", "0"}, {"--probe-rate", "100000"}, {"--stream-url", "not a url"}, {"--origin", "http://x/path"},
		{"--symbols", "A,B,C,D,E,F,G,H,I,J,K,L,M,N,O,P,Q,R,S,T,UU"}, // more than the gateway's 20
	} {
		_, err := Parse(args, env(map[string]string{"VALKEY_PASSWORD": "s3cret"}))
		if err == nil {
			t.Errorf("%v was accepted", args)
		} else if strings.Contains(err.Error(), "s3cret") {
			t.Errorf("%v: the error contains the password", args)
		}
	}
}
