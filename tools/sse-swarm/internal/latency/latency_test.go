package latency

import (
	"sync"
	"testing"
	"time"
)

func TestSinceIsAWholeNumberOfMicrosecondsAndNeverNegative(t *testing.T) {
	now := time.UnixMicro(1_767_364_200_001_234)
	if got, neg := Since(now, 1_767_364_200_000_000); got != 1234 || neg {
		t.Fatalf("got %d %v, want 1234 false", got, neg)
	}
	// a clock that is behind the producer's (another host) is clamped to 0 and flagged, never a negative duration
	if got, neg := Since(now, 1_767_364_200_005_000); got != 0 || !neg {
		t.Fatalf("got %d %v, want 0 true", got, neg)
	}
}

func TestPercentilesOfAKnownSetAreExact(t *testing.T) {
	h := New()
	for v := int64(1); v <= 1000; v++ { // 1..1000 µs, all in the exact range
		h.Record(v)
	}
	if h.Count() != 1000 {
		t.Fatalf("count = %d", h.Count())
	}
	// nearest rank: the smallest value with at least p of the values at or below it
	for _, tc := range []struct {
		permille int
		want     int64
	}{{500, 500}, {950, 950}, {990, 990}, {1000, 1000}, {1, 1}} {
		if got := h.Percentile(tc.permille); got != tc.want {
			t.Errorf("P%d‰ = %d, want %d", tc.permille, got, tc.want)
		}
	}
	if h.Max() != 1000 || h.Min() != 1 {
		t.Fatalf("min/max = %d/%d", h.Min(), h.Max())
	}
}

func TestLargeValuesStayWithinOnePercentAndMaxIsExact(t *testing.T) {
	h := New()
	for _, v := range []int64{300_001, 1_234_567, 9_999_999_999} {
		h.Record(v)
	}
	if h.Max() != 9_999_999_999 {
		t.Fatalf("max = %d, want the exact 9999999999", h.Max())
	}
	p := h.Percentile(500)
	if p < 1_234_567 || p > 1_234_567+1_234_567/100 {
		t.Fatalf("median = %d, want 1234567 within 1%%", p)
	}
	if got := h.Percentile(1000); got != h.Max() {
		t.Fatalf("p100 = %d, want the max %d (a bucket bound never passes the max)", got, h.Max())
	}
}

func TestEmptyHistogramReportsZeros(t *testing.T) {
	h := New()
	if h.Count() != 0 || h.Percentile(990) != 0 || h.Max() != 0 || h.Min() != 0 {
		t.Fatal("an empty histogram must report zeros")
	}
}

func TestRecordIsSafeFromManyGoroutinesAndDoesNotAllocate(t *testing.T) {
	h := New()
	var wg sync.WaitGroup
	for g := 0; g < 8; g++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			for i := int64(0); i < 5000; i++ {
				h.Record(i)
			}
		}()
	}
	wg.Wait()
	if h.Count() != 40000 {
		t.Fatalf("count = %d, want 40000", h.Count())
	}
	if n := testing.AllocsPerRun(100, func() { h.Record(12345) }); n != 0 {
		t.Fatalf("allocs per Record = %v, want 0", n)
	}
}
