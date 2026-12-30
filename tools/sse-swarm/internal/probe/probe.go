// Package probe produces the swarm's own price ticks to the `ticks` topic (D2). Replayed ticks carry historical timestamps and cannot
// time delivery, so each probe tick carries the wall clock at send as tsUs. The event is a Tick v1 (contracts/events/schemas).
package probe

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"time"
)

// Producer sends one record. The Kafka client implements it; tests use a fake.
type Producer interface {
	Produce(ctx context.Context, topic string, key, value []byte) error
}

// Generator builds Tick v1 events.
type Generator struct {
	rand      io.Reader
	datasetID string
}

// NewGenerator returns a generator whose events carry datasetID and whose event ids come from r.
func NewGenerator(r io.Reader, datasetID string) *Generator {
	return &Generator{rand: r, datasetID: datasetID}
}

type payload struct {
	Symbol    string `json:"symbol"`
	TsUs      int64  `json:"tsUs"`
	Seq       int64  `json:"seq"`
	Price     string `json:"price"`
	Qty       string `json:"qty"`
	Side      string `json:"side"`
	DatasetID string `json:"datasetId"`
}

type event struct {
	EventID    string  `json:"eventId"`
	Type       string  `json:"type"`
	Version    int     `json:"version"`
	OccurredAt string  `json:"occurredAt"`
	Payload    payload `json:"payload"`
}

// Event returns the JSON of a Tick v1 for symbol with the given seq and tsUs (microseconds since the epoch). The price is built from
// integers in the contract's 8-decimal scale and moves a little with seq so that it is a believable price.
func (g *Generator) Event(symbol string, seq, tsUs int64) ([]byte, error) {
	var id [16]byte
	if _, err := io.ReadFull(g.rand, id[:]); err != nil {
		return nil, fmt.Errorf("event id: %w", err)
	}
	id[6] = id[6]&0x0f | 0x40
	id[8] = id[8]&0x3f | 0x80
	const scale = 100_000_000
	price := 100*int64(scale) + (seq%1000)*1_000_000 // 100.00000000 .. 109.99000000
	e := event{
		EventID:    fmt.Sprintf("%x-%x-%x-%x-%x", id[0:4], id[4:6], id[6:8], id[8:10], id[10:16]),
		Type:       "Tick",
		Version:    1,
		OccurredAt: time.UnixMicro(tsUs).UTC().Format(time.RFC3339Nano),
		Payload: payload{
			Symbol: symbol, TsUs: tsUs, Seq: seq,
			Price: fmt.Sprintf("%d.%08d", price/scale, price%scale), Qty: "1.00000000", Side: "unknown", DatasetID: g.datasetID,
		},
	}
	return json.Marshal(e)
}

// Params configures Run.
type Params struct {
	Producer      Producer
	Topic         string
	Symbols       []string
	RatePerSecond int // ticks per second per symbol
	Now           func() time.Time
	Rand          io.Reader
	DatasetID     string
}

// Run produces RatePerSecond ticks per second for each symbol until ctx ends, and then returns nil. Each symbol's seq rises by one
// from 1. tsUs is read from Now at the moment of each send.
func Run(ctx context.Context, p Params) error {
	g := NewGenerator(p.Rand, p.DatasetID)
	seqs := make([]int64, len(p.Symbols))
	ticker := time.NewTicker(time.Second / time.Duration(p.RatePerSecond))
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			return nil
		case <-ticker.C:
		}
		for i, sym := range p.Symbols {
			seqs[i]++
			value, err := g.Event(sym, seqs[i], p.Now().UnixMicro())
			if err != nil {
				return err
			}
			if err := p.Producer.Produce(ctx, p.Topic, []byte(sym), value); err != nil {
				if ctx.Err() != nil {
					return nil
				}
				return fmt.Errorf("produce probe tick: %w", err)
			}
		}
	}
}
