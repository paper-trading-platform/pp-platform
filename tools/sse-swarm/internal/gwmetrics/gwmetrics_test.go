package gwmetrics

import (
	"context"
	"net/http"
	"net/http/httptest"
	"testing"
)

const sample = `# HELP streamgw_connections SSE connections open now
# TYPE streamgw_connections gauge
streamgw_connections 5000
# TYPE streamgw_events_sent_total counter
streamgw_events_sent_total{event="order"} 0
streamgw_events_sent_total{event="price"} 1.234567e+06
# TYPE streamgw_slow_consumer_disconnects_total counter
streamgw_slow_consumer_disconnects_total{channel="order"} 0
streamgw_slow_consumer_disconnects_total{channel="price"} 3
streamgw_connections_opened_total 5000
go_goroutines 12000
`

func TestParseKeepsOnlyTheThreeSeriesTheReportNeeds(t *testing.T) {
	c := Parse(sample)
	want := Counters{Connections: 5000, EventsSentPrice: 1234567, EventsSentOrder: 0, SlowConsumerDisconnects: 3}
	if c != want {
		t.Fatalf("got %+v, want %+v", c, want)
	}
}

func TestFetchReadsFromTheMetricsURL(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/metrics" {
			http.NotFound(w, r)
			return
		}
		_, _ = w.Write([]byte(sample))
	}))
	defer srv.Close()
	c, err := Fetch(context.Background(), srv.Client(), srv.URL+"/metrics")
	if err != nil || c.Connections != 5000 {
		t.Fatalf("got %+v %v", c, err)
	}
	if _, err := Fetch(context.Background(), srv.Client(), srv.URL+"/nope"); err == nil {
		t.Fatal("a 404 must be an error")
	}
}
