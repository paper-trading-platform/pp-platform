// Package ticket writes stream tickets straight into Valkey, the way auth does (contracts/redis/keys.json, key "stream-ticket"):
// SET stream-ticket:tk_<32 alphanumerics> <lower-case user uuid> EX 30 NX. The swarm never calls auth (D1).
package ticket

import (
	"context"
	"errors"
	"fmt"
	"io"
	"time"
)

const (
	// KeyPrefix is the contract's key prefix; the token (tk_...) follows it.
	KeyPrefix = "stream-ticket:"
	// TTL is the contract's expiry. A stopped run leaves nothing behind longer than this.
	TTL = 30 * time.Second
	// ConnectionsPerUser is the gateway's limit per user (E5.2); a user id is shared by at most this many connections.
	ConnectionsPerUser = 3

	alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
)

// Store is the one Valkey command the tool needs: SET key value EX ttl NX. It reports false when the key already existed.
type Store interface {
	SetNX(ctx context.Context, key, value string, ttl time.Duration) (bool, error)
}

// NewToken returns "tk_" and 32 characters of [A-Za-z0-9] from r (rejection sampling, so every character is equally likely).
func NewToken(r io.Reader) (string, error) {
	out := make([]byte, 0, 35)
	out = append(out, 't', 'k', '_')
	buf := make([]byte, 64)
	for len(out) < 35 {
		if _, err := io.ReadFull(r, buf); err != nil {
			return "", fmt.Errorf("random token: %w", err)
		}
		for _, b := range buf {
			if b < 248 && len(out) < 35 { // 248 = 4*62: the largest multiple of 62 that fits a byte
				out = append(out, alphabet[int(b)%62])
			}
		}
	}
	return string(out), nil
}

// NewUserID returns a random (version 4) UUID, lower case and hyphenated, as the contract's valuePattern wants.
func NewUserID(r io.Reader) (string, error) {
	var b [16]byte
	if _, err := io.ReadFull(r, b[:]); err != nil {
		return "", fmt.Errorf("random user id: %w", err)
	}
	b[6] = b[6]&0x0f | 0x40
	b[8] = b[8]&0x3f | 0x80
	return fmt.Sprintf("%x-%x-%x-%x-%x", b[0:4], b[4:6], b[6:8], b[8:10], b[10:16]), nil
}

// Write stores a fresh ticket for user and returns its token. A token that already exists (NX said no) is replaced by a new one.
func Write(ctx context.Context, s Store, user string, r io.Reader) (string, error) {
	for attempt := 0; attempt < 3; attempt++ {
		token, err := NewToken(r)
		if err != nil {
			return "", err
		}
		ok, err := s.SetNX(ctx, KeyPrefix+token, user, TTL)
		if err != nil {
			return "", fmt.Errorf("write ticket: %w", err)
		}
		if ok {
			return token, nil
		}
	}
	return "", errors.New("write ticket: three tokens in a row already existed")
}

// UserCount is how many distinct user ids n connections need: ceil(n / 3).
func UserCount(n int) int { return (n + ConnectionsPerUser - 1) / ConnectionsPerUser }

// UserIndex is the index of the user that connection i belongs to (three connections per user).
func UserIndex(i int) int { return i / ConnectionsPerUser }
