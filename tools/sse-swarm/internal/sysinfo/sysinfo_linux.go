//go:build linux

package sysinfo

import (
	"fmt"
	"os"
	"syscall"
)

// PeakRSSKB is this process's peak resident memory in kB (VmHWM).
func PeakRSSKB() (int64, error) {
	f, err := os.Open("/proc/self/status")
	if err != nil {
		return 0, fmt.Errorf("open process status: %w", err)
	}
	defer func() { _ = f.Close() }()
	return ParseVmHWM(f)
}

// EnsureFiles raises the soft open-file limit to the hard one and refuses when it is below n + FileHeadroom.
func EnsureFiles(n int) (uint64, error) {
	return RaiseFileLimit(
		func() (uint64, uint64, error) {
			var l syscall.Rlimit
			err := syscall.Getrlimit(syscall.RLIMIT_NOFILE, &l)
			return l.Cur, l.Max, err
		},
		func(cur, max uint64) error {
			return syscall.Setrlimit(syscall.RLIMIT_NOFILE, &syscall.Rlimit{Cur: cur, Max: max})
		}, n)
}
