// Package swarm opens N SSE connections to the stream gateway at a set ramp, reads them until the run ends, and counts what happened:
// opened, refused (by HTTP status and problem type), dropped (a stream-error with its code, or a close) and the latency of every price.
//
// Each connection is one goroutine with a bounded line reader. The per-event path is a parse, one clock read and one histogram update:
// nothing is printed or allocated per event, so the tool does not measure itself.
package swarm

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"sync"
	"sync/atomic"
	"time"

	"pptrade/tools/sse-swarm/internal/latency"
	"pptrade/tools/sse-swarm/internal/report"
	"pptrade/tools/sse-swarm/internal/sseparse"
	"pptrade/tools/sse-swarm/internal/ticket"
)

// maxLine bounds one SSE line (and so the memory of one connection's reader): a price event is about 100 bytes.
const maxLine = 4096

// settleTimeout is how long Run waits for every connection attempt to be answered before it starts the hold.
const settleTimeout = 30 * time.Second

// Params configures a run.
type Params struct {
	N             int
	RampPerSecond int
	URL           string // the gateway's /stream URL
	Origin        string
	Symbols       []string
	Client        *http.Client
	Tickets       ticket.Store
	Rand          io.Reader
	// Now is the clock the latency is read from (the same clock that stamped the probe ticks).
	Now func() time.Time
	// Duration is how long to read after every connection attempt has been answered. It is used when Hold is nil.
	Duration time.Duration
	// Hold, when set, replaces the Duration timer: the run ends when it returns (tests use it to end on a condition).
	Hold func(ctx context.Context, live *Live)
	// AtEnd, when set, is called once when the hold has ended and before the connections are closed (the caller reads the gateway's
	// counters here, while its connections are still open).
	AtEnd func(live *Live)
}

// Result is what a run counted.
type Result struct {
	report.Result
	Latency     *latency.Histogram // prices read in the hold, after every connection attempt was answered
	RampLatency *latency.Histogram // prices read while connections were still being opened, kept apart
}

// Snapshot is a moment's view of the live counts.
type Snapshot struct {
	Opened, Refused, Dropped int
	WithPrice                int // connections that have read at least one price
}

// Live is the run's live counts. Changes is signalled (never blocks) when a connection opens, is refused, drops, or reads its first price.
type Live struct {
	opened, refused, dropped, withPrice atomic.Int64
	changes                             chan struct{}
}

func newLive() *Live { return &Live{changes: make(chan struct{}, 1)} }

func (l *Live) note() {
	select {
	case l.changes <- struct{}{}:
	default:
	}
}

// Snapshot returns the counts now.
func (l *Live) Snapshot() Snapshot {
	return Snapshot{Opened: int(l.opened.Load()), Refused: int(l.refused.Load()), Dropped: int(l.dropped.Load()), WithPrice: int(l.withPrice.Load())}
}

// Changes wakes a waiter whenever the counts change.
func (l *Live) Changes() <-chan struct{} { return l.changes }

// NewClient returns an HTTP client for long streams: no overall timeout, no compression, bounded dial and header waits.
func NewClient() *http.Client {
	return &http.Client{Transport: &http.Transport{
		DisableCompression:    true,
		MaxIdleConns:          0,
		IdleConnTimeout:       time.Minute,
		DialContext:           dialer.DialContext,
		ResponseHeaderTimeout: 20 * time.Second,
	}}
}

type run struct {
	p       Params
	live    *Live
	hist    *latency.Histogram
	ramp    *latency.Histogram
	mu      sync.Mutex
	refused map[string]int
	dropped map[string]int
	prices  atomic.Int64
	beats   atomic.Int64
	bad     atomic.Int64
	behind  atomic.Int64
	holding atomic.Bool // latency is recorded only once every connection attempt has been answered (not during the ramp)
	query   string
}

// Run executes the swarm and returns what it counted. It returns when the hold ends (or ctx is done) and every connection has stopped.
func Run(ctx context.Context, p Params) Result {
	runCtx, cancel := context.WithCancel(ctx)
	defer cancel()
	r := &run{p: p, live: newLive(), hist: latency.New(), ramp: latency.New(), refused: map[string]int{}, dropped: map[string]int{}, query: strings.Join(p.Symbols, ",")}

	users := make([]string, ticket.UserCount(p.N))
	for i := range users {
		id, err := ticket.NewUserID(p.Rand)
		if err != nil { // the system's random source failed: nothing can be opened
			r.addRefused("user-id-error")
			return r.result(p.N)
		}
		users[i] = id
	}

	var wg sync.WaitGroup
	start := time.Now()
	asked := 0
launch:
	for i := 0; i < p.N; i++ {
		due := time.Duration(i) * time.Second / time.Duration(p.RampPerSecond)
		if wait := due - time.Since(start); wait > 0 {
			t := time.NewTimer(wait)
			select {
			case <-t.C:
			case <-runCtx.Done():
				t.Stop()
				break launch
			}
		} else if runCtx.Err() != nil {
			break
		}
		asked++
		wg.Go(func() { r.connection(runCtx, users[ticket.UserIndex(i)]) })
	}

	if runCtx.Err() == nil {
		r.settle(runCtx, asked)
	}
	r.holding.Store(true)
	if runCtx.Err() == nil {
		if p.Hold != nil {
			p.Hold(runCtx, r.live)
		} else {
			t := time.NewTimer(p.Duration)
			select {
			case <-t.C:
			case <-runCtx.Done():
				t.Stop()
			}
		}
	}
	if p.AtEnd != nil && ctx.Err() == nil {
		p.AtEnd(r.live)
	}
	cancel() // the end of the run: connections still streaming end normally, they are not drops
	wg.Wait()
	return r.result(asked)
}

// settle waits until every attempt has been answered (opened or refused), so a slow ramp does not eat into the hold.
func (r *run) settle(ctx context.Context, asked int) {
	deadline := time.NewTimer(settleTimeout)
	defer deadline.Stop()
	for {
		s := r.live.Snapshot()
		if s.Opened+s.Refused >= asked {
			return
		}
		select {
		case <-r.live.Changes():
		case <-deadline.C:
			return
		case <-ctx.Done():
			return
		}
	}
}

func (r *run) result(asked int) Result {
	r.mu.Lock()
	defer r.mu.Unlock()
	return Result{
		Result: report.Result{
			Asked: asked, Opened: int(r.live.opened.Load()),
			Refused: copyMap(r.refused), Dropped: copyMap(r.dropped),
			Prices: r.prices.Load(), Heartbeats: r.beats.Load(), BadEvents: r.bad.Load(), ClockBehind: r.behind.Load(),
		},
		Latency:     r.hist,
		RampLatency: r.ramp,
	}
}

func copyMap(m map[string]int) map[string]int {
	out := make(map[string]int, len(m))
	for k, v := range m {
		out[k] = v
	}
	return out
}

func (r *run) addRefused(key string) {
	r.mu.Lock()
	r.refused[key]++
	r.mu.Unlock()
	r.live.refused.Add(1)
	r.live.note()
}

func (r *run) addDropped(key string) {
	r.mu.Lock()
	r.dropped[key]++
	r.mu.Unlock()
	r.live.dropped.Add(1)
	r.live.note()
}

var errStreamError = errors.New("stream-error event")

// connection writes a ticket, opens the stream and reads it until it ends.
func (r *run) connection(ctx context.Context, user string) {
	token, err := ticket.Write(ctx, r.p.Tickets, user, r.p.Rand)
	if err != nil {
		if ctx.Err() == nil {
			r.addRefused("ticket-write-error")
		}
		return
	}
	u, err := url.Parse(r.p.URL)
	if err != nil {
		r.addRefused("bad-url")
		return
	}
	u.RawQuery = "ticket=" + token + "&symbols=" + r.query
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, u.String(), nil)
	if err != nil {
		r.addRefused("bad-url")
		return
	}
	req.Header.Set("Accept", "text/event-stream")
	req.Header.Set("Origin", r.p.Origin)
	resp, err := r.p.Client.Do(req)
	if err != nil {
		if ctx.Err() == nil {
			r.addRefused("connect-error")
		}
		return
	}
	defer func() { _ = resp.Body.Close() }()
	if resp.StatusCode != http.StatusOK {
		body, _ := io.ReadAll(io.LimitReader(resp.Body, 4096))
		r.addRefused(refusalKey(resp.StatusCode, body))
		return
	}
	r.live.opened.Add(1)
	r.live.note()

	var (
		code      string
		gotPrice  bool
		sawStream bool
	)
	err = sseparse.Parse(resp.Body, maxLine, func(e sseparse.Event) error {
		switch e.Name {
		case "price":
			ts, ok := sseparse.ExtractInt(e.Data, "tsUs")
			if !ok {
				r.bad.Add(1)
				return nil
			}
			r.prices.Add(1)
			us, behind := latency.Since(r.p.Now(), ts)
			if r.holding.Load() {
				r.hist.Record(us)
			} else {
				r.ramp.Record(us)
			}
			if behind {
				r.behind.Add(1)
			}
			if !gotPrice {
				gotPrice = true
				r.live.withPrice.Add(1)
				r.live.note()
			}
		case "heartbeat":
			r.beats.Add(1)
		case "stream-error":
			code = streamErrorCode(e.Data)
			sawStream = true
			return errStreamError
		}
		return nil
	})
	switch {
	case sawStream:
		r.addDropped("stream-error:" + code)
	case ctx.Err() != nil:
		// the run ended: a normal end, not a drop
	case errors.Is(err, io.EOF), errors.Is(err, io.ErrUnexpectedEOF):
		r.addDropped("closed")
	case errors.Is(err, sseparse.ErrLineTooLong):
		r.addDropped("line-too-long")
	default:
		r.addDropped("read-error")
	}
}

// streamErrorCode reads the `code` of a stream-error event (rare, so a real JSON decode is fine).
func streamErrorCode(data []byte) string {
	var e struct {
		Code string `json:"code"`
	}
	if json.Unmarshal(data, &e) != nil || e.Code == "" {
		return "unknown"
	}
	return e.Code
}

// refusalKey names a refusal by its HTTP status and the problem type of the body, for example
// "429 urn:pptrade:problem:too-many-connections".
func refusalKey(status int, body []byte) string {
	var p struct {
		Type string `json:"type"`
	}
	if json.Unmarshal(body, &p) != nil || p.Type == "" {
		return fmt.Sprintf("%d (no problem type)", status)
	}
	if len(p.Type) > 100 {
		p.Type = p.Type[:100]
	}
	return fmt.Sprintf("%d %s", status, p.Type)
}
