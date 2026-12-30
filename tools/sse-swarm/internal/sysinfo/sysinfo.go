// Package sysinfo reads the tool's own peak memory and raises its open-file limit.
package sysinfo

import (
	"bufio"
	"fmt"
	"io"
	"strconv"
	"strings"
)

// ParseVmHWM reads the peak resident set size, in kB, from the text of /proc/self/status.
func ParseVmHWM(r io.Reader) (int64, error) {
	sc := bufio.NewScanner(r)
	for sc.Scan() {
		rest, ok := strings.CutPrefix(sc.Text(), "VmHWM:")
		if !ok {
			continue
		}
		fields := strings.Fields(rest)
		if len(fields) == 0 {
			break
		}
		kb, err := strconv.ParseInt(fields[0], 10, 64)
		if err != nil {
			return 0, fmt.Errorf("VmHWM %q: %w", fields[0], err)
		}
		return kb, nil
	}
	return 0, fmt.Errorf("no VmHWM line in the process status")
}

// FileHeadroom is how many descriptors beyond one per connection the process needs (Valkey, Kafka, metrics, the standard streams).
const FileHeadroom = 100

// RaiseFileLimit raises the soft open-file limit to the hard one and checks that it is at least n + FileHeadroom. It returns the soft
// limit in force. get and set wrap getrlimit and setrlimit so the check can be tested.
func RaiseFileLimit(get func() (cur, max uint64, err error), set func(cur, max uint64) error, n int) (uint64, error) {
	need := uint64(n) + FileHeadroom
	cur, hard, err := get()
	if err != nil {
		return 0, fmt.Errorf("read the open-file limit: %w", err)
	}
	if hard < need {
		return cur, fmt.Errorf("the open-file hard limit is %d, but %d connections need at least %d (N + %d): raise it (ulimit -Hn) or lower N", hard, n, need, FileHeadroom)
	}
	if cur < hard {
		if err := set(hard, hard); err == nil {
			cur = hard
		}
	}
	if cur < need {
		return cur, fmt.Errorf("the open-file soft limit is %d and could not be raised; %d connections need at least %d (N + %d)", cur, n, need, FileHeadroom)
	}
	return cur, nil
}
