package sysinfo

import (
	"errors"
	"strings"
	"testing"
)

func TestParseVmHWM(t *testing.T) {
	status := "Name:\tsse-swarm\nVmPeak:\t  900000 kB\nVmHWM:\t  123456 kB\nVmRSS:\t  100000 kB\n"
	kb, err := ParseVmHWM(strings.NewReader(status))
	if err != nil || kb != 123456 {
		t.Fatalf("got %d %v", kb, err)
	}
	if _, err := ParseVmHWM(strings.NewReader("Name:\tx\n")); err == nil {
		t.Fatal("a status without VmHWM must be an error")
	}
	if _, err := ParseVmHWM(strings.NewReader("VmHWM:\tlots kB\n")); err == nil {
		t.Fatal("a bad number must be an error")
	}
}

func TestRaiseFileLimit(t *testing.T) {
	type lim struct{ cur, max uint64 }
	run := func(start lim, n int) (lim, uint64, error) {
		cur := start
		got, err := RaiseFileLimit(
			func() (uint64, uint64, error) { return cur.cur, cur.max, nil },
			func(c, m uint64) error { cur = lim{c, m}; return nil }, n)
		return cur, got, err
	}
	// the soft limit is raised to the hard one
	l, got, err := run(lim{1024, 1 << 20}, 5000)
	if err != nil || l.cur != 1<<20 || got != 1<<20 {
		t.Fatalf("raise: %+v %d %v", l, got, err)
	}
	// refuses when even the hard limit is below N + 100, and says the numbers
	_, _, err = run(lim{1024, 4000}, 5000)
	if err == nil || !strings.Contains(err.Error(), "5100") || !strings.Contains(err.Error(), "4000") {
		t.Fatalf("err = %v, want one naming 5100 and 4000", err)
	}
	// exactly N + 100 is enough
	if _, _, err = run(lim{100, 5100}, 5000); err != nil {
		t.Fatal(err)
	}
	// a failing Setrlimit with a soft limit that is already enough is fine; one that is not enough is an error
	_, err = RaiseFileLimit(func() (uint64, uint64, error) { return 10000, 20000, nil }, func(uint64, uint64) error { return errors.New("denied") }, 5000)
	if err != nil {
		t.Fatalf("soft limit already enough: %v", err)
	}
	_, err = RaiseFileLimit(func() (uint64, uint64, error) { return 1024, 20000, nil }, func(uint64, uint64) error { return errors.New("denied") }, 5000)
	if err == nil {
		t.Fatal("a refused raise with a too-small soft limit must be an error")
	}
}
