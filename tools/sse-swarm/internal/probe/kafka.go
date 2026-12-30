package probe

import (
	"context"
	"fmt"
	"time"

	"github.com/twmb/franz-go/pkg/kgo"
)

// Kafka is a Producer over franz-go. It waits for each record to be stored (acks=all on a single node is quick) and sets no linger, so
// the time a tick waits to be sent stays out of the latency.
type Kafka struct{ cl *kgo.Client }

// NewKafka connects lazily to the seed brokers.
func NewKafka(brokers []string) (*Kafka, error) {
	cl, err := kgo.NewClient(
		kgo.SeedBrokers(brokers...),
		kgo.ProducerLinger(0),
		kgo.RecordDeliveryTimeout(10*time.Second),            // a missing topic fails the run in 10 s instead of retrying for ever
		kgo.RecordPartitioner(kgo.StickyKeyPartitioner(nil)), // key = symbol, so one symbol stays in one partition, as ingestion does
	)
	if err != nil {
		return nil, fmt.Errorf("kafka client: %w", err)
	}
	return &Kafka{cl: cl}, nil
}

// Produce sends one record and waits for its confirmation.
func (k *Kafka) Produce(ctx context.Context, topic string, key, value []byte) error {
	return k.cl.ProduceSync(ctx, &kgo.Record{Topic: topic, Key: key, Value: value}).FirstErr()
}

// Close closes the client.
func (k *Kafka) Close() { k.cl.Close() }
