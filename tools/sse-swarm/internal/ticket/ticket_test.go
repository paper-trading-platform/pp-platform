package ticket

import (
	"context"
	"crypto/rand"
	"encoding/json"
	"os"
	"regexp"
	"testing"
	"time"
)

// the contract's patterns are read from contracts/redis/keys.json, never copied here
func contractPatterns(t *testing.T) (keyPat, valuePat *regexp.Regexp, ttl time.Duration) {
	t.Helper()
	raw, err := os.ReadFile("../../../../contracts/redis/keys.json")
	if err != nil {
		t.Fatal(err)
	}
	var doc struct {
		Keys []struct {
			Name         string `json:"name"`
			KeyPattern   string `json:"keyPattern"`
			ValuePattern string `json:"valuePattern"`
			TTLSeconds   int    `json:"ttlSeconds"`
		} `json:"keys"`
	}
	if err := json.Unmarshal(raw, &doc); err != nil {
		t.Fatal(err)
	}
	for _, k := range doc.Keys {
		if k.Name == "stream-ticket" {
			return regexp.MustCompile(k.KeyPattern), regexp.MustCompile(k.ValuePattern), time.Duration(k.TTLSeconds) * time.Second
		}
	}
	t.Fatal("stream-ticket is not in keys.json")
	return nil, nil, 0
}

type put struct {
	key, value string
	ttl        time.Duration
}

type fakeStore struct {
	puts []put
	// taken makes the next SetNX report that the key already existed
	taken bool
}

func (f *fakeStore) SetNX(_ context.Context, key, value string, ttl time.Duration) (bool, error) {
	if f.taken {
		f.taken = false
		return false, nil
	}
	f.puts = append(f.puts, put{key, value, ttl})
	return true, nil
}

func TestWrittenTicketMatchesTheContractKeyValueAndTTL(t *testing.T) {
	keyPat, valuePat, ttl := contractPatterns(t)
	st := &fakeStore{}
	for i := 0; i < 200; i++ {
		user, err := NewUserID(rand.Reader)
		if err != nil {
			t.Fatal(err)
		}
		token, err := Write(context.Background(), st, user, rand.Reader)
		if err != nil {
			t.Fatal(err)
		}
		last := st.puts[len(st.puts)-1]
		if !keyPat.MatchString(last.key) {
			t.Fatalf("key %q does not match the contract pattern %s", last.key, keyPat)
		}
		if !valuePat.MatchString(last.value) {
			t.Fatalf("value %q does not match the contract pattern %s", last.value, valuePat)
		}
		if last.ttl != ttl {
			t.Fatalf("ttl = %v, want the contract's %v", last.ttl, ttl)
		}
		if last.key != KeyPrefix+token || last.value != user {
			t.Fatalf("stored %q=%q for token %q user %q", last.key, last.value, token, user)
		}
	}
}

func TestTokensAreDistinctAndUsersAreLowerCaseUUIDs(t *testing.T) {
	_, valuePat, _ := contractPatterns(t)
	seen := map[string]bool{}
	for i := 0; i < 2000; i++ {
		tok, err := NewToken(rand.Reader)
		if err != nil {
			t.Fatal(err)
		}
		if seen[tok] {
			t.Fatalf("token %q repeated", tok)
		}
		seen[tok] = true
		u, err := NewUserID(rand.Reader)
		if err != nil {
			t.Fatal(err)
		}
		if !valuePat.MatchString(u) {
			t.Fatalf("user %q is not a lower-case UUID", u)
		}
	}
}

func TestWriteRetriesWhenTheKeyAlreadyExists(t *testing.T) {
	st := &fakeStore{taken: true}
	if _, err := Write(context.Background(), st, "11111111-2222-4333-8444-555555555555", rand.Reader); err != nil {
		t.Fatal(err)
	}
	if len(st.puts) != 1 {
		t.Fatalf("puts = %d, want 1 (the first NX collided, the second wrote)", len(st.puts))
	}
}

func TestUserCountIsCeilNOver3AndConnectionsShareUsersByThrees(t *testing.T) {
	for n, want := range map[int]int{1: 1, 3: 1, 4: 2, 5000: 1667, 100: 34} {
		if got := UserCount(n); got != want {
			t.Errorf("UserCount(%d) = %d, want %d", n, got, want)
		}
	}
	for i, want := range []int{0, 0, 0, 1, 1, 1, 2} {
		if got := UserIndex(i); got != want {
			t.Errorf("UserIndex(%d) = %d, want %d", i, got, want)
		}
	}
}
