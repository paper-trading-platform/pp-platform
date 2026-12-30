//go:build !linux

package sysinfo

import "errors"

// PeakRSSKB is only available on Linux (/proc).
func PeakRSSKB() (int64, error) {
	return 0, errors.New("peak memory is read from /proc and needs Linux")
}

// EnsureFiles is only implemented on Linux, the platform the stack runs on.
func EnsureFiles(int) (uint64, error) {
	return 0, errors.New("the open-file check needs Linux: run the swarm on the Docker host or a Linux machine")
}
