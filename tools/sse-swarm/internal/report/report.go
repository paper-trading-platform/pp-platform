// Package report prints a run's numbers as a table and as JSON. Latency is whole microseconds. No secret is ever part of a report.
package report

import (
	"encoding/json"
	"fmt"
	"io"
	"sort"

	"pptrade/tools/sse-swarm/internal/gwmetrics"
	"pptrade/tools/sse-swarm/internal/latency"
)

// Counters are the gateway's series (see package gwmetrics).
type Counters = gwmetrics.Counters

// RunInfo is what was asked for, and the machine the tool ran on.
type RunInfo struct {
	Connections        int      `json:"connections"`
	RampPerSecond      int      `json:"rampPerSecond"`
	DurationSeconds    int64    `json:"durationSeconds"`
	Symbols            []string `json:"symbols"`
	ProbeRatePerSecond int      `json:"probeRatePerSecond"`
	CPUs               int      `json:"cpus"`
}

// Result is what the swarm counted (the swarm package fills it; the histogram is turned into Latency here).
type Result struct {
	Asked       int            `json:"asked"`
	Opened      int            `json:"opened"`
	Refused     map[string]int `json:"refused"`
	Dropped     map[string]int `json:"dropped"`
	Prices      int64          `json:"prices"`
	Heartbeats  int64          `json:"heartbeats"`
	BadEvents   int64          `json:"badEvents"`   // price events whose tsUs could not be read
	ClockBehind int64          `json:"clockBehind"` // prices stamped after the tool's own clock (counted as 0 µs)
}

// Latency is the time from the tick's tsUs to the client reading the price, in microseconds.
type Latency struct {
	Count int64 `json:"count"`
	MinUs int64 `json:"minUs"`
	P50Us int64 `json:"p50Us"`
	P95Us int64 `json:"p95Us"`
	P99Us int64 `json:"p99Us"`
	MaxUs int64 `json:"maxUs"`
}

// FromHistogram summarises a histogram.
func FromHistogram(h *latency.Histogram) Latency {
	return Latency{Count: h.Count(), MinUs: h.Min(), P50Us: h.Percentile(500), P95Us: h.Percentile(950), P99Us: h.Percentile(990), MaxUs: h.Max()}
}

// Gateway is the gateway's counters before and after the run.
type Gateway struct {
	Before Counters `json:"before"`
	After  Counters `json:"after"`
}

// Report is the whole report.
type Report struct {
	Run           RunInfo  `json:"run"`
	Result        Result   `json:"-"`
	Latency       Latency  `json:"latency"`
	RampLatency   Latency  `json:"rampLatency"`
	ToolPeakRSSKB int64    `json:"toolPeakRssKb"`
	Gateway       *Gateway `json:"gateway,omitempty"`
}

// notes are printed with every report: what the numbers do and do not mean.
var notes = []string{
	"latency = the client's clock when it read the price event minus the probe tick's tsUs (one host, one clock); it includes Kafka, the gateway's conflation (a client gets the newest tick of a symbol once per 250 ms flush) and the swarm's own reading",
	"conflation caps a client at 4 prices per second per symbol, whatever the probe rate",
	"order events are not exercised (they need the ledger); heartbeats are counted",
}

type jsonDoc struct {
	Run          RunInfo        `json:"run"`
	Asked        int            `json:"asked"`
	Opened       int            `json:"opened"`
	Refused      map[string]int `json:"refused"`
	RefusedTotal int            `json:"refusedTotal"`
	Dropped      map[string]int `json:"dropped"`
	DroppedTotal int            `json:"droppedTotal"`
	Prices       int64          `json:"prices"`
	Heartbeats   int64          `json:"heartbeats"`
	BadEvents    int64          `json:"badEvents"`
	ClockBehind  int64          `json:"clockBehind"`
	Latency      Latency        `json:"latency"`
	RampLatency  Latency        `json:"rampLatency"`
	PeakRSSKB    int64          `json:"toolPeakRssKb"`
	Gateway      *Gateway       `json:"gateway,omitempty"`
	Notes        []string       `json:"notes"`
}

func total(m map[string]int) int {
	n := 0
	for _, v := range m {
		n += v
	}
	return n
}

// WriteJSON prints the report as indented JSON.
func WriteJSON(w io.Writer, r Report) error {
	doc := jsonDoc{
		Run: r.Run, Asked: r.Result.Asked, Opened: r.Result.Opened,
		Refused: nonNil(r.Result.Refused), RefusedTotal: total(r.Result.Refused),
		Dropped: nonNil(r.Result.Dropped), DroppedTotal: total(r.Result.Dropped),
		Prices: r.Result.Prices, Heartbeats: r.Result.Heartbeats, BadEvents: r.Result.BadEvents, ClockBehind: r.Result.ClockBehind,
		Latency: r.Latency, RampLatency: r.RampLatency, PeakRSSKB: r.ToolPeakRSSKB, Gateway: r.Gateway, Notes: notes,
	}
	enc := json.NewEncoder(w)
	enc.SetIndent("", "  ")
	return enc.Encode(doc)
}

func nonNil(m map[string]int) map[string]int {
	if m == nil {
		return map[string]int{}
	}
	return m
}

func keys(m map[string]int) []string {
	out := make([]string, 0, len(m))
	for k := range m {
		out = append(out, k)
	}
	sort.Strings(out)
	return out
}

// WriteTable prints the report for a person.
func WriteTable(w io.Writer, r Report) {
	p := func(format string, a ...any) { _, _ = fmt.Fprintf(w, format, a...) }
	p("sse-swarm report\n")
	p("  run:            N=%d, ramp %d/s, hold %ds after every connection attempt was answered, symbols %v at %d ticks/s each, %d CPUs\n",
		r.Run.Connections, r.Run.RampPerSecond, r.Run.DurationSeconds, r.Run.Symbols, r.Run.ProbeRatePerSecond, r.Run.CPUs)
	p("  connections:    asked %d, opened %d, refused %d, unanswered at end %d, dropped %d\n", r.Result.Asked, r.Result.Opened, total(r.Result.Refused),
		max(0, r.Result.Asked-r.Result.Opened-total(r.Result.Refused)), total(r.Result.Dropped))
	for _, k := range keys(r.Result.Refused) {
		p("    refused  %-60s %d\n", k, r.Result.Refused[k])
	}
	for _, k := range keys(r.Result.Dropped) {
		p("    dropped  %-60s %d\n", k, r.Result.Dropped[k])
	}
	p("  events:         prices %d, heartbeats %d, unreadable prices %d, clock-behind prices %d\n", r.Result.Prices, r.Result.Heartbeats, r.Result.BadEvents, r.Result.ClockBehind)
	p("  latency (µs, hold only): n=%d  min %d  p50 %d  p95 %d  p99 %d  max %d\n", r.Latency.Count, r.Latency.MinUs, r.Latency.P50Us, r.Latency.P95Us, r.Latency.P99Us, r.Latency.MaxUs)
	p("  latency (µs, ramp):      n=%d  min %d  p50 %d  p95 %d  p99 %d  max %d (while connections were still opening; not in the line above)\n", r.RampLatency.Count, r.RampLatency.MinUs, r.RampLatency.P50Us, r.RampLatency.P95Us, r.RampLatency.P99Us, r.RampLatency.MaxUs)
	p("  tool peak RSS:  %d kB\n", r.ToolPeakRSSKB)
	if g := r.Gateway; g != nil {
		p("  gateway (before -> after):\n")
		p("    streamgw_connections                              %d -> %d\n", g.Before.Connections, g.After.Connections)
		p("    streamgw_events_sent_total{event=\"price\"}         %d -> %d\n", g.Before.EventsSentPrice, g.After.EventsSentPrice)
		p("    streamgw_events_sent_total{event=\"order\"}         %d -> %d\n", g.Before.EventsSentOrder, g.After.EventsSentOrder)
		p("    streamgw_slow_consumer_disconnects_total          %d -> %d\n", g.Before.SlowConsumerDisconnects, g.After.SlowConsumerDisconnects)
	}
	for _, n := range notes {
		p("  note: %s\n", n)
	}
}
