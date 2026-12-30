package probe

import (
	"bytes"
	"context"
	"crypto/rand"
	"encoding/json"
	"os"
	"regexp"
	"sync"
	"testing"
	"time"
)

// The Tick v1 schema is read from contracts/events (nothing here validates with a JSON Schema library: D3 allows no other dependency),
// so the check mirrors the schema field by field: required keys and no others, the const type and version, the enum for side and the
// patterns of Symbol, Price8 and Qty8 from common.schema.json, the Uuid and date-time formats, seq >= 1, tsUs >= 0, datasetId non-empty.
func load(t *testing.T, path string) map[string]any {
	t.Helper()
	raw, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	var m map[string]any
	if err := json.Unmarshal(raw, &m); err != nil {
		t.Fatal(err)
	}
	return m
}

func strs(v any) []string {
	var out []string
	for _, x := range v.([]any) {
		out = append(out, x.(string))
	}
	return out
}

func TestProbeTickValidatesAgainstTickV1(t *testing.T) {
	schema := load(t, "../../../../contracts/events/schemas/tick.v1.schema.json")
	common := load(t, "../../../../contracts/events/schemas/common.schema.json")
	defs := common["$defs"].(map[string]any)
	pat := func(name string) *regexp.Regexp {
		return regexp.MustCompile(defs[name].(map[string]any)["pattern"].(string))
	}
	symbolRe, priceRe, qtyRe := pat("Symbol"), pat("Price8"), pat("Qty8")
	uuidRe := regexp.MustCompile(`^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$`) // format: uuid

	g := NewGenerator(rand.Reader, "sse-swarm.synthetic")
	nowUs := int64(1_767_364_200_123_456)
	for seq := int64(1); seq <= 50; seq++ {
		value, err := g.Event("SWARMPROBE", seq, nowUs+seq)
		if err != nil {
			t.Fatal(err)
		}
		var top map[string]json.RawMessage
		if err := json.Unmarshal(value, &top); err != nil {
			t.Fatal(err)
		}
		props := schema["properties"].(map[string]any)
		for _, k := range strs(schema["required"]) {
			if _, ok := top[k]; !ok {
				t.Fatalf("missing required %q in %s", k, value)
			}
		}
		if len(top) != len(props) { // additionalProperties: false
			t.Fatalf("keys = %d, schema has %d: %s", len(top), len(props), value)
		}
		var env struct {
			EventID    string `json:"eventId"`
			Type       string `json:"type"`
			Version    int    `json:"version"`
			OccurredAt string `json:"occurredAt"`
			Payload    map[string]json.RawMessage
		}
		if err := json.Unmarshal(value, &env); err != nil {
			t.Fatal(err)
		}
		if env.Type != props["type"].(map[string]any)["const"] || float64(env.Version) != props["version"].(map[string]any)["const"] {
			t.Fatalf("type/version = %s/%d", env.Type, env.Version)
		}
		if !uuidRe.MatchString(env.EventID) {
			t.Fatalf("eventId %q is not a uuid", env.EventID)
		}
		if _, err := time.Parse(time.RFC3339, env.OccurredAt); err != nil {
			t.Fatalf("occurredAt %q: %v", env.OccurredAt, err)
		}
		pp := props["payload"].(map[string]any)
		for _, k := range strs(pp["required"]) {
			if _, ok := env.Payload[k]; !ok {
				t.Fatalf("payload misses %q", k)
			}
		}
		if len(env.Payload) != len(pp["properties"].(map[string]any)) {
			t.Fatalf("payload has keys the schema does not: %s", value)
		}
		var p struct {
			Symbol    string `json:"symbol"`
			TsUs      int64  `json:"tsUs"`
			Seq       int64  `json:"seq"`
			Price     string `json:"price"`
			Qty       string `json:"qty"`
			Side      string `json:"side"`
			DatasetID string `json:"datasetId"`
		}
		if err := json.Unmarshal(top["payload"], &p); err != nil {
			t.Fatal(err)
		}
		if bytes.ContainsAny(env.Payload["tsUs"], ".eE\"") || bytes.ContainsAny(env.Payload["seq"], ".eE\"") {
			t.Fatalf("tsUs and seq must be JSON integers: %s", value)
		}
		sideOK := false
		for _, s := range strs(pp["properties"].(map[string]any)["side"].(map[string]any)["enum"]) {
			sideOK = sideOK || s == p.Side
		}
		switch {
		case !symbolRe.MatchString(p.Symbol), !priceRe.MatchString(p.Price), !qtyRe.MatchString(p.Qty), !sideOK:
			t.Fatalf("payload fails the contract patterns: %s", value)
		case p.TsUs != nowUs+seq || p.Seq != seq || p.DatasetID != "sse-swarm.synthetic":
			t.Fatalf("tsUs/seq/datasetId wrong: %s", value)
		}
	}
}

func TestEventIDsAreDistinct(t *testing.T) {
	g := NewGenerator(rand.Reader, "sse-swarm.synthetic")
	seen := map[string]bool{}
	for i := int64(1); i <= 500; i++ {
		v, err := g.Event("SWARMPROBE", i, i)
		if err != nil {
			t.Fatal(err)
		}
		var e struct {
			EventID string `json:"eventId"`
		}
		_ = json.Unmarshal(v, &e)
		if seen[e.EventID] {
			t.Fatalf("eventId %q repeated", e.EventID)
		}
		seen[e.EventID] = true
	}
}

type fakeProducer struct {
	mu   sync.Mutex
	recs []struct{ topic, key, value string }
	done chan struct{}
	want int
}

func (f *fakeProducer) Produce(_ context.Context, topic string, key, value []byte) error {
	f.mu.Lock()
	defer f.mu.Unlock()
	f.recs = append(f.recs, struct{ topic, key, value string }{topic, string(key), string(value)})
	if len(f.recs) == f.want {
		close(f.done)
	}
	return nil
}

func TestRunProducesRisingSeqPerSymbolKeyedBySymbolWithTheClockAsTsUs(t *testing.T) {
	fp := &fakeProducer{done: make(chan struct{}), want: 12}
	var clockMu sync.Mutex
	clock := time.UnixMicro(1_700_000_000_000_000)
	now := func() time.Time {
		clockMu.Lock()
		defer clockMu.Unlock()
		clock = clock.Add(7 * time.Microsecond)
		return clock
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	errc := make(chan error, 1)
	go func() {
		errc <- Run(ctx, Params{Producer: fp, Topic: "ticks", Symbols: []string{"AAA", "BBB"}, RatePerSecond: 1000, Now: now, Rand: rand.Reader, DatasetID: "sse-swarm.synthetic"})
	}()
	<-fp.done
	cancel()
	if err := <-errc; err != nil {
		t.Fatalf("Run returned %v on cancel, want nil", err)
	}
	fp.mu.Lock()
	defer fp.mu.Unlock()
	lastSeq := map[string]int64{}
	lastTs := int64(0)
	for _, r := range fp.recs {
		var e struct {
			Payload struct {
				Symbol string `json:"symbol"`
				TsUs   int64  `json:"tsUs"`
				Seq    int64  `json:"seq"`
			} `json:"payload"`
		}
		if err := json.Unmarshal([]byte(r.value), &e); err != nil {
			t.Fatal(err)
		}
		if r.topic != "ticks" || r.key != e.Payload.Symbol {
			t.Fatalf("topic/key = %s/%s for symbol %s", r.topic, r.key, e.Payload.Symbol)
		}
		if e.Payload.Seq != lastSeq[r.key]+1 {
			t.Fatalf("%s seq = %d after %d, want +1", r.key, e.Payload.Seq, lastSeq[r.key])
		}
		lastSeq[r.key] = e.Payload.Seq
		if e.Payload.TsUs <= lastTs {
			t.Fatalf("tsUs %d does not follow %d: it must come from the clock at send", e.Payload.TsUs, lastTs)
		}
		lastTs = e.Payload.TsUs
	}
}
