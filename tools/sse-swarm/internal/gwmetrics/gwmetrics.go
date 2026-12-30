// Package gwmetrics reads three counters from the stream gateway's /metrics (Prometheus text format) before and after a run.
package gwmetrics

import (
	"bufio"
	"context"
	"fmt"
	"io"
	"net/http"
	"strconv"
	"strings"
)

// Counters are the gateway series the report shows. Counters are whole numbers; the text format may write a big one as 1.2e+06.
type Counters struct {
	Connections             int64 `json:"streamgwConnections"`
	EventsSentPrice         int64 `json:"streamgwEventsSentPrice"`
	EventsSentOrder         int64 `json:"streamgwEventsSentOrder"`
	SlowConsumerDisconnects int64 `json:"streamgwSlowConsumerDisconnects"` // price and order channels together
}

// Parse reads the exposition text and keeps the series the report needs.
func Parse(text string) Counters {
	var c Counters
	sc := bufio.NewScanner(strings.NewReader(text))
	sc.Buffer(make([]byte, 0, 64*1024), 1<<20)
	for sc.Scan() {
		line := sc.Text()
		if strings.HasPrefix(line, "#") {
			continue
		}
		i := strings.LastIndexByte(line, ' ')
		if i < 0 {
			continue
		}
		series, raw := line[:i], strings.TrimSpace(line[i+1:])
		f, err := strconv.ParseFloat(raw, 64) // a counter's text form only; not used for time
		if err != nil {
			continue
		}
		v := int64(f)
		switch {
		case series == "streamgw_connections":
			c.Connections = v
		case series == `streamgw_events_sent_total{event="price"}`:
			c.EventsSentPrice = v
		case series == `streamgw_events_sent_total{event="order"}`:
			c.EventsSentOrder = v
		case strings.HasPrefix(series, "streamgw_slow_consumer_disconnects_total{"):
			c.SlowConsumerDisconnects += v
		}
	}
	return c
}

// Fetch GETs the metrics URL and parses it.
func Fetch(ctx context.Context, client *http.Client, url string) (Counters, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
	if err != nil {
		return Counters{}, fmt.Errorf("gateway metrics request: %w", err)
	}
	resp, err := client.Do(req)
	if err != nil {
		return Counters{}, fmt.Errorf("gateway metrics: %w", err)
	}
	defer func() { _ = resp.Body.Close() }()
	if resp.StatusCode != http.StatusOK {
		return Counters{}, fmt.Errorf("gateway metrics: HTTP %d", resp.StatusCode)
	}
	body, err := io.ReadAll(io.LimitReader(resp.Body, 4<<20))
	if err != nil {
		return Counters{}, fmt.Errorf("gateway metrics body: %w", err)
	}
	return Parse(string(body)), nil
}
