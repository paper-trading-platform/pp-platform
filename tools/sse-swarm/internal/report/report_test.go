package report

import (
	"bytes"
	"encoding/json"
	"strings"
	"testing"
)

func sample() Report {
	return Report{
		Run:           RunInfo{Connections: 100, RampPerSecond: 50, DurationSeconds: 60, Symbols: []string{"SWARMPROBE"}, ProbeRatePerSecond: 20, CPUs: 12},
		Result:        Result{Asked: 100, Opened: 98, Refused: map[string]int{"429 urn:pptrade:problem:too-many-connections": 2}, Dropped: map[string]int{"stream-error:slow-consumer": 1, "closed": 3}, Prices: 5000, Heartbeats: 300},
		Latency:       Latency{Count: 5000, P50Us: 52000, P95Us: 180000, P99Us: 240000, MaxUs: 410000},
		ToolPeakRSSKB: 54321,
		Gateway: &Gateway{
			Before: Counters{Connections: 0, EventsSentPrice: 10},
			After:  Counters{Connections: 98, EventsSentPrice: 5010, SlowConsumerDisconnects: 1},
		},
	}
}

func TestJSONHasTheCountsAndNoSecrets(t *testing.T) {
	var buf bytes.Buffer
	if err := WriteJSON(&buf, sample()); err != nil {
		t.Fatal(err)
	}
	var m map[string]any
	if err := json.Unmarshal(buf.Bytes(), &m); err != nil {
		t.Fatal(err)
	}
	for _, k := range []string{"run", "asked", "opened", "refused", "refusedTotal", "dropped", "droppedTotal", "prices", "heartbeats", "latency", "toolPeakRssKb", "gateway", "notes"} {
		if _, ok := m[k]; !ok {
			t.Errorf("JSON has no %q: %s", k, buf.String())
		}
	}
	if m["refusedTotal"].(float64) != 2 || m["droppedTotal"].(float64) != 4 {
		t.Fatalf("totals: %v %v", m["refusedTotal"], m["droppedTotal"])
	}
	// latency is whole microseconds: no fraction anywhere in the document
	if strings.Contains(buf.String(), "52000.") {
		t.Fatal("latency must be an integer")
	}
	for _, bad := range []string{"assword", "secret"} {
		if strings.Contains(buf.String(), bad) {
			t.Fatalf("JSON mentions %q", bad)
		}
	}
}

func TestTableShowsEveryNumberAndTheCaveats(t *testing.T) {
	var buf bytes.Buffer
	WriteTable(&buf, sample())
	out := buf.String()
	for _, want := range []string{
		"asked", "100", "opened", "98",
		"429 urn:pptrade:problem:too-many-connections", "stream-error:slow-consumer", "closed",
		"p50", "52000", "p95", "180000", "p99", "240000", "max", "410000",
		"54321", "streamgw_connections", "98",
		"conflation", "order events",
	} {
		if !strings.Contains(out, want) {
			t.Errorf("table lacks %q:\n%s", want, out)
		}
	}
}

func TestWithoutGatewayMetricsThereIsNoGatewaySection(t *testing.T) {
	r := sample()
	r.Gateway = nil
	var buf bytes.Buffer
	WriteTable(&buf, r)
	if strings.Contains(buf.String(), "streamgw_") {
		t.Fatal("gateway section printed without --gateway-metrics")
	}
}
