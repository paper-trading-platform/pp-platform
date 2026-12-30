package swarm

import (
	"context"
	"crypto/rand"
	"fmt"
	"net/http"
	"net/http/httptest"
	"pptrade/tools/sse-swarm/internal/latency"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"pptrade/tools/sse-swarm/internal/ticket"
)

const t0 = int64(1_767_364_200_000_000) // the probe tick's tsUs in the fake server, in µs

type memStore struct {
	mu     sync.Mutex
	tokens map[string]string // key -> user
}

func (m *memStore) SetNX(_ context.Context, key, value string, _ time.Duration) (bool, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	if m.tokens == nil {
		m.tokens = map[string]string{}
	}
	if _, ok := m.tokens[key]; ok {
		return false, nil
	}
	m.tokens[key] = value
	return true, nil
}

func (m *memStore) has(token string) bool {
	m.mu.Lock()
	defer m.mu.Unlock()
	_, ok := m.tokens[ticket.KeyPrefix+token]
	return ok
}

func (m *memStore) users() int {
	m.mu.Lock()
	defer m.mu.Unlock()
	u := map[string]bool{}
	for _, v := range m.tokens {
		u[v] = true
	}
	return len(u)
}

// gateway is a fake stream gateway. The n-th request (counting from 0) behaves by n%5: 0 is refused with a 429 problem, 1 sends a
// price and a stream-error slow-consumer and ends, 2 sends a price and just closes, 3 and 4 stream a price and a heartbeat until the
// client goes away.
func gateway(t *testing.T, st *memStore) *httptest.Server {
	var n atomic.Int64
	return httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if got := r.Header.Get("Origin"); got != "http://dash.test" {
			t.Errorf("Origin = %q", got)
		}
		if r.URL.Query().Get("symbols") != "SWARMPROBE" {
			t.Errorf("symbols = %q", r.URL.Query().Get("symbols"))
		}
		if !st.has(r.URL.Query().Get("ticket")) {
			t.Errorf("ticket %q was not written before the request", r.URL.Query().Get("ticket"))
		}
		k := n.Add(1) - 1
		if k%5 == 0 {
			w.Header().Set("Content-Type", "application/problem+json")
			w.WriteHeader(http.StatusTooManyRequests)
			_, _ = fmt.Fprint(w, `{"type":"urn:pptrade:problem:too-many-connections","title":"At most 3 connections per user","status":429}`)
			return
		}
		w.Header().Set("Content-Type", "text/event-stream")
		fl := w.(http.Flusher)
		_, _ = fmt.Fprint(w, ": connected\n\n")
		_, _ = fmt.Fprintf(w, "event: price\ndata: {\"symbol\":\"SWARMPROBE\",\"price\":\"100.00000000\",\"tsUs\":%d,\"seq\":1}\n\n", t0)
		switch k % 5 {
		case 1:
			_, _ = fmt.Fprint(w, "event: stream-error\ndata: {\"code\":\"slow-consumer\",\"message\":\"x\"}\n\n")
			fl.Flush()
			return
		case 2:
			fl.Flush()
			return
		}
		_, _ = fmt.Fprint(w, "event: heartbeat\ndata: {\"serverTime\":\"2026-01-02T14:30:20Z\"}\n\n")
		fl.Flush()
		<-r.Context().Done()
	}))
}

// holdUntil returns a Hold that blocks until cond is true of the live counts (no sleeping: it wakes on each change).
func holdUntil(cond func(Snapshot) bool) func(context.Context, *Live) {
	return func(ctx context.Context, l *Live) {
		for !cond(l.Snapshot()) {
			select {
			case <-l.Changes():
			case <-ctx.Done():
				return
			}
		}
	}
}

// bounded gives a test a deadline: a condition that is never met ends the run (and fails the assertions) instead of hanging the suite.
func bounded(t *testing.T) context.Context {
	t.Helper()
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	t.Cleanup(cancel)
	return ctx
}

func params(srv *httptest.Server, st *memStore, n int, hold func(context.Context, *Live)) Params {
	return Params{
		N: n, RampPerSecond: 1_000_000, URL: srv.URL + "/stream", Origin: "http://dash.test", Symbols: []string{"SWARMPROBE"},
		Client: srv.Client(), Tickets: st, Rand: rand.Reader, Hold: hold,
		Now: func() time.Time { return time.UnixMicro(t0 + 1500) },
	}
}

func TestRunCountsOpenedRefusedAndDroppedAndTimesPrices(t *testing.T) {
	st := &memStore{}
	srv := gateway(t, st)
	defer srv.Close()
	res := Run(bounded(t), params(srv, st, 10, holdUntil(func(s Snapshot) bool {
		return s.Refused == 2 && s.Dropped == 4 && s.WithPrice == 8
	})))
	if res.Asked != 10 || res.Opened != 8 {
		t.Fatalf("asked/opened = %d/%d, want 10/8", res.Asked, res.Opened)
	}
	if got := res.Refused["429 urn:pptrade:problem:too-many-connections"]; got != 2 || len(res.Refused) != 1 {
		t.Fatalf("refused = %v", res.Refused)
	}
	// a stream-error is a DROP with its code; a close with no stream-error is a drop too; neither is a normal end
	if res.Dropped["stream-error:slow-consumer"] != 2 || res.Dropped["closed"] != 2 || len(res.Dropped) != 2 {
		t.Fatalf("dropped = %v", res.Dropped)
	}
	if res.Prices < 8 || res.Heartbeats < 4 {
		t.Fatalf("prices/heartbeats = %d/%d", res.Prices, res.Heartbeats)
	}
	// the latency is the injected clock minus the tick's tsUs, in whole µs, for every price: in the hold, or kept apart in the ramp
	if res.Latency.Count()+res.RampLatency.Count() != res.Prices {
		t.Fatalf("latency samples hold %d + ramp %d, want %d", res.Latency.Count(), res.RampLatency.Count(), res.Prices)
	}
	for name, h := range map[string]*latency.Histogram{"hold": res.Latency, "ramp": res.RampLatency} {
		if h.Count() > 0 && (h.Percentile(500) != 1500 || h.Max() != 1500 || h.Min() != 1500) {
			t.Fatalf("%s latency p50/max/min = %d/%d/%d, want 1500", name, h.Percentile(500), h.Max(), h.Min())
		}
	}
	if st.users() != 4 { // ceil(10/3) users, at most 3 connections each
		t.Fatalf("users = %d, want 4", st.users())
	}
}

func TestTheEndOfTheRunIsNotADrop(t *testing.T) {
	st := &memStore{}
	srv := gateway(t, st)
	defer srv.Close()
	// N=5 -> request 0 is refused, 1 and 2 drop, 3 and 4 stream; the end of the hold must not turn the two streams into drops
	res := Run(bounded(t), params(srv, st, 5, holdUntil(func(s Snapshot) bool { return s.Refused == 1 && s.Dropped == 2 && s.WithPrice == 4 })))
	total := 0
	for _, v := range res.Dropped {
		total += v
	}
	if total != 2 {
		t.Fatalf("dropped = %v, want 2 (the two that were still streaming at the end are normal ends)", res.Dropped)
	}
}

func TestRefusalKey(t *testing.T) {
	tests := []struct {
		status int
		body   string
		want   string
	}{
		{429, `{"type":"urn:pptrade:problem:too-many-connections","status":429}`, "429 urn:pptrade:problem:too-many-connections"},
		{401, `{"type":"urn:pptrade:problem:ticket-invalid"}`, "401 urn:pptrade:problem:ticket-invalid"},
		{403, `not json`, "403 (no problem type)"},
		{500, ``, "500 (no problem type)"},
		{502, `{"type":""}`, "502 (no problem type)"},
	}
	for _, tc := range tests {
		if got := refusalKey(tc.status, []byte(tc.body)); got != tc.want {
			t.Errorf("refusalKey(%d, %q) = %q, want %q", tc.status, tc.body, got, tc.want)
		}
	}
}

func TestAConnectionThatCannotBeMadeIsRefusedAsAConnectError(t *testing.T) {
	st := &memStore{}
	srv := gateway(t, st)
	srv.Close() // nothing listens any more
	res := Run(bounded(t), params(srv, st, 3, holdUntil(func(s Snapshot) bool { return s.Refused == 3 })))
	if res.Refused["connect-error"] != 3 || res.Opened != 0 {
		t.Fatalf("refused = %v opened = %d", res.Refused, res.Opened)
	}
}

func TestAtEndRunsOnceAfterTheHoldAndBeforeTheConnectionsAreClosed(t *testing.T) {
	st := &memStore{}
	srv := gateway(t, st)
	defer srv.Close()
	p := params(srv, st, 4, holdUntil(func(s Snapshot) bool { return s.Refused == 1 && s.Dropped == 2 && s.WithPrice == 3 }))
	calls := 0
	var openAtEnd int
	p.AtEnd = func(l *Live) {
		calls++
		openAtEnd = l.Snapshot().Opened - l.Snapshot().Dropped // streams still up when the gateway's counters are read
	}
	res := Run(bounded(t), p)
	if calls != 1 {
		t.Fatalf("AtEnd calls = %d, want 1", calls)
	}
	if openAtEnd != 1 || res.Opened != 3 {
		t.Fatalf("open at the end = %d (want 1), opened = %d (want 3)", openAtEnd, res.Opened)
	}
}
