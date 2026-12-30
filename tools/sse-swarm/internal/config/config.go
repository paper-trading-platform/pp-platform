// Package config reads the swarm's settings: flags with environment fallbacks. The Valkey password comes from the environment only
// (a flag would show in the process list) and is never put into a message.
package config

import (
	"errors"
	"flag"
	"fmt"
	"io"
	"net"
	"net/url"
	"os"
	"regexp"
	"strconv"
	"strings"
	"time"
)

// AckFlag is the explicit switch for a Valkey address that is not local (D6).
const AckFlag = "--i-understand-this-writes-tickets"

// Config is one run's settings.
type Config struct {
	StreamURL      string
	Origin         string
	ValkeyAddr     string
	ValkeyPassword string // from VALKEY_PASSWORD only
	KafkaBrokers   []string
	KafkaTopic     string
	Connections    int
	RampPerSecond  int
	Duration       time.Duration
	Symbols        []string
	ProbeRate      int // ticks per second per symbol
	GatewayMetrics string
	JSON           bool
	Acknowledged   bool
}

var symbolPattern = regexp.MustCompile(`^[A-Z0-9]{2,20}$`)

const maxSymbols = 20 // the gateway's limit per connection

// Parse reads args (without the program name) and the environment through getenv.
func Parse(args []string, getenv func(string) string) (Config, error) {
	var (
		c       Config
		brokers string
		symbols string
		bad     []error
	)
	str := func(name string, def string) string {
		if v := strings.TrimSpace(getenv(name)); v != "" {
			return v
		}
		return def
	}
	integer := func(name string, def int) int {
		v := strings.TrimSpace(getenv(name))
		if v == "" {
			return def
		}
		n, err := strconv.Atoi(v)
		if err != nil {
			bad = append(bad, fmt.Errorf("%s must be a whole number", name))
			return def
		}
		return n
	}
	dur := func(name string, def time.Duration) time.Duration {
		v := strings.TrimSpace(getenv(name))
		if v == "" {
			return def
		}
		d, err := time.ParseDuration(v)
		if err != nil {
			bad = append(bad, fmt.Errorf("%s must be a duration such as 60s", name))
			return def
		}
		return d
	}
	fs := flag.NewFlagSet("sse-swarm", flag.ContinueOnError)
	fs.SetOutput(io.Discard)
	fs.StringVar(&c.StreamURL, "stream-url", str("SWARM_STREAM_URL", "http://127.0.0.1:8090/stream"), "the gateway's /stream URL (env SWARM_STREAM_URL)")
	fs.StringVar(&c.Origin, "origin", str("SWARM_ORIGIN", "http://localhost:8088"), "the Origin header, the gateway's STREAM_ALLOWED_ORIGIN (env SWARM_ORIGIN)")
	fs.StringVar(&c.ValkeyAddr, "valkey-addr", str("VALKEY_ADDR", "127.0.0.1:6379"), "host:port of the Valkey that holds the tickets (env VALKEY_ADDR; password: VALKEY_PASSWORD only)")
	fs.StringVar(&brokers, "kafka-brokers", str("KAFKA_BROKERS", "127.0.0.1:29092"), "seed brokers, comma-separated (env KAFKA_BROKERS)")
	fs.StringVar(&c.KafkaTopic, "kafka-topic", str("SWARM_KAFKA_TOPIC", "ticks"), "the ticks topic (env SWARM_KAFKA_TOPIC)")
	fs.IntVar(&c.Connections, "n", integer("SWARM_CONNECTIONS", 5000), "connections to open (env SWARM_CONNECTIONS)")
	fs.IntVar(&c.RampPerSecond, "ramp", integer("SWARM_RAMP", 200), "connections opened per second (env SWARM_RAMP)")
	fs.DurationVar(&c.Duration, "duration", dur("SWARM_DURATION", 60*time.Second), "how long to read after the last connection opened (env SWARM_DURATION)")
	fs.StringVar(&symbols, "symbols", str("SWARM_SYMBOLS", "SWARMPROBE"), "probe symbols, comma-separated; every client subscribes to all (env SWARM_SYMBOLS)")
	fs.IntVar(&c.ProbeRate, "probe-rate", integer("SWARM_PROBE_RATE", 20), "probe ticks per second per symbol (env SWARM_PROBE_RATE)")
	fs.StringVar(&c.GatewayMetrics, "gateway-metrics", str("SWARM_GATEWAY_METRICS", ""), "the gateway's /metrics URL, to show its counters before and after (env SWARM_GATEWAY_METRICS)")
	fs.BoolVar(&c.JSON, "json", false, "print the report as JSON")
	fs.BoolVar(&c.Acknowledged, "i-understand-this-writes-tickets", false, "allow a Valkey that is not local: the tool writes stream tickets into it")
	if err := fs.Parse(args); err != nil {
		if errors.Is(err, flag.ErrHelp) {
			fs.SetOutput(os.Stderr)
			fs.PrintDefaults()
		}
		return Config{}, fmt.Errorf("flags: %w", err)
	}
	c.ValkeyPassword = getenv("VALKEY_PASSWORD")
	for _, b := range strings.Split(brokers, ",") {
		if b = strings.TrimSpace(b); b != "" {
			c.KafkaBrokers = append(c.KafkaBrokers, b)
		}
	}
	for _, s := range strings.Split(symbols, ",") {
		c.Symbols = append(c.Symbols, strings.TrimSpace(s))
	}
	if err := errors.Join(append(bad, c.validate())...); err != nil {
		return Config{}, fmt.Errorf("configuration: %w", err)
	}
	if err := CheckTarget(c.ValkeyAddr, c.Acknowledged); err != nil {
		return Config{}, err
	}
	return c, nil
}

// ProbePrefix starts every probe symbol (SWARMPROBE, SWARMPROBE2, …). No real instrument has it.
const ProbePrefix = "SWARMPROBE"

func (c Config) validate() error {
	var errs []error
	if c.Connections < 1 {
		errs = append(errs, errors.New("-n must be at least 1"))
	}
	if c.RampPerSecond < 1 {
		errs = append(errs, errors.New("--ramp must be at least 1"))
	}
	if c.Duration <= 0 {
		errs = append(errs, errors.New("--duration must be positive"))
	}
	if c.ProbeRate < 1 || c.ProbeRate > 1000 {
		errs = append(errs, errors.New("--probe-rate must be from 1 to 1000"))
	}
	if len(c.Symbols) > maxSymbols {
		errs = append(errs, fmt.Errorf("--symbols: at most %d (the gateway's limit per connection)", maxSymbols))
	}
	for _, s := range c.Symbols {
		if !symbolPattern.MatchString(s) {
			errs = append(errs, errors.New("--symbols must be upper-case letters and digits, 2 to 20 characters each, comma-separated"))
			break
		}
		// a real instrument as a probe would take over its latest price on the stack (wall-clock tsUs always wins) and mix
		// replayed prices into the latency; only symbols of the reserved probe family are allowed
		if !strings.HasPrefix(s, ProbePrefix) {
			errs = append(errs, fmt.Errorf("--symbols: %q is not a probe symbol; every probe symbol starts with %s", s, ProbePrefix))
			break
		}
	}
	if u, err := url.Parse(c.StreamURL); err != nil || (u.Scheme != "http" && u.Scheme != "https") || u.Host == "" {
		errs = append(errs, errors.New("--stream-url must be an http or https URL"))
	}
	if u, err := url.Parse(c.Origin); err != nil || (u.Scheme != "http" && u.Scheme != "https") || u.Host == "" || (u.Path != "" && u.Path != "/") || u.RawQuery != "" {
		errs = append(errs, errors.New("--origin must be one origin such as http://localhost:8088 (no path)"))
	}
	if len(c.KafkaBrokers) == 0 {
		errs = append(errs, errors.New("--kafka-brokers is empty"))
	}
	return errors.Join(errs...)
}

// CheckTarget refuses a Valkey that is not clearly a dev or throwaway one unless the explicit flag was given (D6). Local means a
// loopback address, "localhost", or a compose service name (one label, no dots, not an IP).
func CheckTarget(valkeyAddr string, acknowledged bool) error {
	if acknowledged {
		return nil
	}
	host := valkeyAddr
	if h, _, err := net.SplitHostPort(valkeyAddr); err == nil {
		host = h
	}
	host = strings.Trim(host, "[]")
	if host == "localhost" {
		return nil
	}
	if ip := net.ParseIP(host); ip != nil {
		if ip.IsLoopback() {
			return nil
		}
	} else if host != "" && !strings.Contains(host, ".") {
		return nil // a compose service name
	}
	return fmt.Errorf("refusing to write stream tickets into %q: it is not a loopback address or a compose service name; if this is a dev or throwaway stack, add %s", valkeyAddr, AckFlag)
}
