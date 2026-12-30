// Package sseparse reads a text/event-stream with a bounded line buffer and no allocation per event. The swarm runs one parser per
// connection, so the per-event path is only a scan of the bytes.
package sseparse

import (
	"bufio"
	"bytes"
	"errors"
	"io"
)

// ErrLineTooLong is returned when one line is longer than the bound the caller gave.
var ErrLineTooLong = errors.New("sse line longer than the bound")

// Event is one message. Data is only valid during the callback (the buffer is reused). Name is "message" when the stream gave none.
type Event struct {
	Name string
	Data []byte
}

// Parse reads r until it ends and calls fn for each complete event. It returns fn's error, ErrLineTooLong, a read error, or io.EOF
// when the stream ended cleanly (so the caller can tell "the server closed" from a failure). An event cut off by the end of the stream
// is dropped, as the SSE standard says.
func Parse(r io.Reader, maxLine int, fn func(Event) error) error {
	br := bufio.NewReaderSize(r, maxLine)
	var data []byte
	name := ""
	have := false
	for {
		line, err := br.ReadSlice('\n')
		if err != nil {
			if errors.Is(err, bufio.ErrBufferFull) {
				return ErrLineTooLong
			}
			return err
		}
		line = bytes.TrimSuffix(line, []byte{'\n'})
		line = bytes.TrimSuffix(line, []byte{'\r'})
		if len(line) == 0 { // a blank line ends the event
			if have {
				n := name
				if n == "" {
					n = "message"
				}
				if err := fn(Event{Name: n, Data: data}); err != nil {
					return err
				}
			}
			data, name, have = data[:0], "", false
			continue
		}
		if line[0] == ':' { // a comment
			continue
		}
		field, value := line, []byte(nil)
		if i := bytes.IndexByte(line, ':'); i >= 0 {
			field, value = line[:i], line[i+1:]
			if len(value) > 0 && value[0] == ' ' {
				value = value[1:]
			}
		}
		switch string(field) { // no allocation: the compiler compares the bytes
		case "event":
			name = eventName(value)
		case "data":
			if have {
				data = append(data, '\n')
			}
			data = append(data, value...)
			have = true
		}
	}
}

// eventName returns a constant string for the names the swarm switches on, so no string is made per event.
func eventName(b []byte) string {
	switch string(b) {
	case "price":
		return "price"
	case "heartbeat":
		return "heartbeat"
	case "stream-error":
		return "stream-error"
	case "order":
		return "order"
	}
	return string(b)
}

// ExtractInt finds `"key":<digits>` in a flat JSON object and returns the number. It accepts only plain non-negative integers that fit
// an int64 (no sign, fraction, exponent or quotes), and it does not allocate. It reads the first occurrence of the key.
func ExtractInt(data []byte, key string) (int64, bool) {
	// the pattern "key": is built on the stack by scanning, so there is no allocation
	for i := 0; i+len(key)+3 <= len(data); i++ {
		if data[i] != '"' || string(data[i+1:i+1+len(key)]) != key || data[i+1+len(key)] != '"' || data[i+2+len(key)] != ':' {
			continue
		}
		j := i + 3 + len(key)
		start := j
		var n int64
		for ; j < len(data) && data[j] >= '0' && data[j] <= '9'; j++ {
			d := int64(data[j] - '0')
			if n > (1<<63-1-d)/10 {
				return 0, false
			}
			n = n*10 + d
		}
		if j == start || (j < len(data) && data[j] != ',' && data[j] != '}') {
			return 0, false
		}
		return n, true
	}
	return 0, false
}
