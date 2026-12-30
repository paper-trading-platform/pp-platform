// Package latency holds the swarm's latency numbers: whole microseconds, an HDR-style histogram, no floating point.
package latency

import (
	"math/bits"
	"sync/atomic"
	"time"
)

// Values below exactBelow (2.048 ms) are kept exactly; above, each power of two is split into 1,024 buckets, so a reported percentile
// is at most 1/1024 (under 0.1 %) above the true value. The maximum and minimum are always exact.
const (
	subBits    = 10
	subCount   = 1 << subBits // 1024
	exactBelow = 2 * subCount // 2048
	maxBuckets = (64 - subBits) * subCount
)

// Histogram is safe for many goroutines. Record is one bucket lookup and atomic adds: no allocation, no lock.
type Histogram struct {
	buckets [maxBuckets]atomic.Int64
	count   atomic.Int64
	max     atomic.Int64
	min     atomic.Int64 // value+1, so that zero means "nothing recorded yet"
}

// New returns an empty histogram.
func New() *Histogram { return &Histogram{} }

// Since is the latency of a tick: the clock's microseconds minus the tick's tsUs. Integer maths only. A tick stamped in the clock's
// future (clocks of two hosts disagree) gives 0 and behind=true, never a negative value.
func Since(now time.Time, tsUs int64) (us int64, behind bool) {
	d := now.UnixMicro() - tsUs
	if d < 0 {
		return 0, true
	}
	return d, false
}

func index(v int64) int {
	if v < exactBelow {
		return int(v)
	}
	shift := bits.Len64(uint64(v)) - (subBits + 1)
	return subCount*(shift+1) + int(v>>shift) - subCount
}

// bounds returns the lowest and highest value of a bucket.
func bounds(idx int) (lo, hi int64) {
	if idx < exactBelow {
		return int64(idx), int64(idx)
	}
	shift := idx/subCount - 1
	m := int64(subCount + idx%subCount)
	return m << shift, (m << shift) + (1 << shift) - 1
}

// Record adds one value in microseconds (negative values count as 0).
func (h *Histogram) Record(us int64) {
	if us < 0 {
		us = 0
	}
	h.buckets[index(us)].Add(1)
	h.count.Add(1)
	for {
		m := h.max.Load()
		if us <= m || h.max.CompareAndSwap(m, us) {
			break
		}
	}
	for {
		m := h.min.Load()
		if (m != 0 && us+1 >= m) || h.min.CompareAndSwap(m, us+1) {
			break
		}
	}
}

// Count is how many values were recorded.
func (h *Histogram) Count() int64 { return h.count.Load() }

// Max is the largest value recorded (exact), or 0.
func (h *Histogram) Max() int64 { return h.max.Load() }

// Min is the smallest value recorded (exact), or 0.
func (h *Histogram) Min() int64 {
	if m := h.min.Load(); m > 0 {
		return m - 1
	}
	return 0
}

// Percentile returns the value at the given permille (500 = median, 990 = p99) by the nearest-rank rule: the smallest value with at
// least that share of the values at or below it. A bucket's upper bound is reported, never above the maximum.
func (h *Histogram) Percentile(permille int) int64 {
	total := h.count.Load()
	if total == 0 {
		return 0
	}
	rank := (total*int64(permille) + 999) / 1000
	if rank < 1 {
		rank = 1
	}
	var seen int64
	for i := range h.buckets {
		seen += h.buckets[i].Load()
		if seen >= rank {
			_, hi := bounds(i)
			if m := h.max.Load(); hi > m {
				return m
			}
			return hi
		}
	}
	return h.max.Load()
}
