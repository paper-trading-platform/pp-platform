// Package valkey is the ticket store over go-redis (the client the stream gateway uses too).
package valkey

import (
	"context"
	"fmt"
	"time"

	"github.com/redis/go-redis/v9"
)

// Store writes keys with SET key value EX ttl NX.
type Store struct{ rdb *redis.Client }

// New connects lazily. The password is passed to the client and is never printed or put into an error.
func New(addr, password string, poolSize int) *Store {
	return &Store{rdb: redis.NewClient(&redis.Options{
		Addr: addr, Password: password, DB: 0, PoolSize: poolSize,
		DialTimeout: 5 * time.Second, ReadTimeout: 5 * time.Second, WriteTimeout: 5 * time.Second,
	})}
}

// SetNX stores value under key for ttl, only if the key does not exist.
func (s *Store) SetNX(ctx context.Context, key, value string, ttl time.Duration) (bool, error) {
	ok, err := s.rdb.SetNX(ctx, key, value, ttl).Result()
	if err != nil {
		return false, fmt.Errorf("valkey SET NX: %w", err) // the client's errors do not carry the password
	}
	return ok, nil
}

// Ping checks the connection.
func (s *Store) Ping(ctx context.Context) error {
	if err := s.rdb.Ping(ctx).Err(); err != nil {
		return fmt.Errorf("valkey ping: %w", err)
	}
	return nil
}

// Close closes the pool.
func (s *Store) Close() error { return s.rdb.Close() }
