// Command sse-swarm opens up to thousands of SSE connections to the stream gateway and reports how long a price takes from the probe
// tick's timestamp to the client reading it. It writes stream tickets straight into Valkey: point it only at a dev or throwaway stack.
package main

import (
	"context"
	"crypto/rand"
	"errors"
	"fmt"
	"net/http"
	"os"
	"os/signal"
	"runtime"
	"strings"
	"syscall"
	"time"

	"pptrade/tools/sse-swarm/internal/config"
	"pptrade/tools/sse-swarm/internal/gwmetrics"
	"pptrade/tools/sse-swarm/internal/probe"
	"pptrade/tools/sse-swarm/internal/report"
	"pptrade/tools/sse-swarm/internal/swarm"
	"pptrade/tools/sse-swarm/internal/sysinfo"
	"pptrade/tools/sse-swarm/internal/valkey"
)

func main() { os.Exit(run(os.Args[1:], os.Getenv)) }

func run(args []string, getenv func(string) string) int {
	cfg, err := config.Parse(args, getenv)
	if err != nil {
		fmt.Fprintln(os.Stderr, "error:", err)
		return 2
	}
	limit, err := sysinfo.EnsureFiles(cfg.Connections)
	if err != nil {
		fmt.Fprintln(os.Stderr, "error:", err)
		return 2
	}
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	store := valkey.New(cfg.ValkeyAddr, cfg.ValkeyPassword, 64)
	defer func() { _ = store.Close() }()
	pingCtx, cancelPing := context.WithTimeout(ctx, 5*time.Second)
	err = store.Ping(pingCtx)
	cancelPing()
	if err != nil {
		fmt.Fprintf(os.Stderr, "error: cannot reach Valkey at %s (the password, if any, is read from VALKEY_PASSWORD): %v\n", cfg.ValkeyAddr, err)
		return 1
	}
	producer, err := probe.NewKafka(cfg.KafkaBrokers)
	if err != nil {
		fmt.Fprintln(os.Stderr, "error:", err)
		return 1
	}
	defer producer.Close()

	httpc := &http.Client{Timeout: 10 * time.Second}
	var gw *report.Gateway
	if cfg.GatewayMetrics != "" {
		before, err := gwmetrics.Fetch(ctx, httpc, cfg.GatewayMetrics)
		if err != nil {
			fmt.Fprintln(os.Stderr, "error:", err)
			return 1
		}
		gw = &report.Gateway{Before: before}
	}

	fmt.Fprintf(os.Stderr, "sse-swarm: N=%d, ramp %d/s, hold %s, symbols %s at %d ticks/s each (open-file limit %d)\n",
		cfg.Connections, cfg.RampPerSecond, cfg.Duration, strings.Join(cfg.Symbols, ","), cfg.ProbeRate, limit)

	runCtx, cancel := context.WithCancel(ctx)
	defer cancel()
	probeDone := make(chan error, 1)
	go func() {
		err := probe.Run(runCtx, probe.Params{
			Producer: producer, Topic: cfg.KafkaTopic, Symbols: cfg.Symbols, RatePerSecond: cfg.ProbeRate,
			Now: time.Now, Rand: rand.Reader, DatasetID: "sse-swarm.synthetic",
		})
		if err != nil {
			cancel() // without prices the run measures nothing
		}
		probeDone <- err
	}()

	res := swarm.Run(runCtx, swarm.Params{
		N: cfg.Connections, RampPerSecond: cfg.RampPerSecond, URL: cfg.StreamURL, Origin: cfg.Origin, Symbols: cfg.Symbols,
		Client: swarm.NewClient(), Tickets: store, Rand: rand.Reader, Now: time.Now, Duration: cfg.Duration,
		// the gateway's "after" counters are read at the end of the hold, while the swarm's connections are still open
		AtEnd: func(*swarm.Live) {
			if gw == nil {
				return
			}
			after, err := gwmetrics.Fetch(context.Background(), httpc, cfg.GatewayMetrics)
			if err != nil {
				fmt.Fprintln(os.Stderr, "warning:", err)
				gw = nil
				return
			}
			gw.After = after
		},
	})
	cancel()
	probeErr := <-probeDone

	rss, err := sysinfo.PeakRSSKB()
	if err != nil {
		fmt.Fprintln(os.Stderr, "warning:", err)
	}
	rep := report.Report{
		Run: report.RunInfo{
			Connections: cfg.Connections, RampPerSecond: cfg.RampPerSecond, DurationSeconds: int64(cfg.Duration / time.Second),
			Symbols: cfg.Symbols, ProbeRatePerSecond: cfg.ProbeRate, CPUs: runtime.NumCPU(),
		},
		Result: res.Result, Latency: report.FromHistogram(res.Latency), RampLatency: report.FromHistogram(res.RampLatency), ToolPeakRSSKB: rss, Gateway: gw,
	}
	if cfg.JSON {
		if err := report.WriteJSON(os.Stdout, rep); err != nil {
			fmt.Fprintln(os.Stderr, "error:", err)
			return 1
		}
	} else {
		report.WriteTable(os.Stdout, rep)
	}
	if probeErr != nil && !errors.Is(probeErr, context.Canceled) {
		fmt.Fprintln(os.Stderr, "error: the probe producer failed, the run is not a measurement:", probeErr)
		return 1
	}
	return 0
}
