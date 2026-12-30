package sseparse

import (
	"errors"
	"io"
	"strings"
	"testing"
)

type ev struct{ name, data string }

func collect(t *testing.T, in string, maxLine int) ([]ev, error) {
	t.Helper()
	var got []ev
	err := Parse(strings.NewReader(in), maxLine, func(e Event) error {
		got = append(got, ev{e.Name, string(e.Data)})
		return nil
	})
	if errors.Is(err, io.EOF) { // the stream ended cleanly
		err = nil
	}
	return got, err
}

func TestParse(t *testing.T) {
	tests := []struct {
		name string
		in   string
		want []ev
	}{
		{"price", "event: price\ndata: {\"symbol\":\"SWARMPROBE\",\"tsUs\":1}\n\n", []ev{{"price", `{"symbol":"SWARMPROBE","tsUs":1}`}}},
		{"heartbeat", "event: heartbeat\ndata: {\"serverTime\":\"2026-01-02T14:30:20Z\"}\n\n", []ev{{"heartbeat", `{"serverTime":"2026-01-02T14:30:20Z"}`}}},
		{"stream-error", "event: stream-error\ndata: {\"code\":\"slow-consumer\",\"message\":\"x\"}\n\n", []ev{{"stream-error", `{"code":"slow-consumer","message":"x"}`}}},
		{"multi-line data is joined with a line feed", "event: price\ndata: a\ndata: b\ndata:c\n\n", []ev{{"price", "a\nb\nc"}}},
		{"comments and ids are ignored", ": connected\n\nevent: order\nid: 7\ndata: {}\n\n", []ev{{"order", "{}"}}},
		{"CRLF lines", "event: price\r\ndata: 1\r\n\r\n", []ev{{"price", "1"}}},
		{"the name does not leak into the next event", "event: price\ndata: 1\n\ndata: 2\n\n", []ev{{"price", "1"}, {"message", "2"}}},
		{"an event cut off at the end is dropped", "event: price\ndata: 1\n\nevent: price\ndata: 2", []ev{{"price", "1"}}},
		{"a blank block without data is not an event", "event: price\n\n\n", nil},
		{"unknown fields and retry are ignored", "retry: 5000\nfoo: bar\nevent: price\ndata: 1\n\n", []ev{{"price", "1"}}},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			got, err := collect(t, tc.in, 1024)
			if err != nil {
				t.Fatal(err)
			}
			if len(got) != len(tc.want) {
				t.Fatalf("got %v, want %v", got, tc.want)
			}
			for i := range got {
				if got[i] != tc.want[i] {
					t.Fatalf("event %d = %v, want %v", i, got[i], tc.want[i])
				}
			}
		})
	}
}

func TestParseRefusesALineLongerThanTheBound(t *testing.T) {
	_, err := collect(t, "data: "+strings.Repeat("x", 5000)+"\n\n", 256)
	if !errors.Is(err, ErrLineTooLong) {
		t.Fatalf("err = %v, want ErrLineTooLong", err)
	}
}

func TestParseReturnsTheCallbacksErrorAndReadErrors(t *testing.T) {
	stop := errors.New("stop")
	err := Parse(strings.NewReader("data: 1\n\ndata: 2\n\n"), 64, func(Event) error { return stop })
	if !errors.Is(err, stop) {
		t.Fatalf("err = %v, want the callback's", err)
	}
	// a clean end of the stream is io.EOF, so the caller can tell "closed" from a failure
	err = Parse(strings.NewReader("data: 1\n\n"), 64, func(Event) error { return nil })
	if !errors.Is(err, io.EOF) {
		t.Fatalf("err = %v, want io.EOF", err)
	}
}

func TestTheEventNamesAreTheConstantsTheCallerSwitchesOn(t *testing.T) {
	for _, n := range []string{"price", "heartbeat", "stream-error", "order"} {
		got, err := collect(t, "event: "+n+"\ndata: 1\n\n", 64)
		if err != nil || len(got) != 1 || got[0].name != n {
			t.Fatalf("%s: got %v %v", n, got, err)
		}
	}
}

func TestExtractTsUsReadsTheIntegerWithoutAllocating(t *testing.T) {
	data := []byte(`{"symbol":"SWARMPROBE","price":"100.00000000","tsUs":1767364200123456,"seq":42}`)
	got, ok := ExtractInt(data, "tsUs")
	if !ok || got != 1767364200123456 {
		t.Fatalf("got %d %v", got, ok)
	}
	if n := testing.AllocsPerRun(100, func() { _, _ = ExtractInt(data, "tsUs") }); n != 0 {
		t.Fatalf("allocs = %v, want 0", n)
	}
	for _, bad := range []string{`{"seq":1}`, `{"tsUs":"5"}`, `{"tsUs":-5}`, `{"tsUs":1.5}`, `{"tsUs":}`, `{"tsUs":99999999999999999999}`} {
		if _, ok := ExtractInt([]byte(bad), "tsUs"); ok {
			t.Errorf("%s was accepted", bad)
		}
	}
}
