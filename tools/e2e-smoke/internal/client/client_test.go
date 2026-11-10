package client

import (
	"context"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestRegisterAndLogin(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		switch r.URL.Path {
		case "/api/auth/register":
			if r.Method != http.MethodPost {
				t.Errorf("method %s", r.Method)
			}
			if string(body) == "" || !strings.Contains(string(body), `"email":"trader@example.org"`) {
				t.Errorf("body %s", body)
			}
			w.WriteHeader(http.StatusCreated)
			_, _ = w.Write([]byte(`{"userId":"3f1e2d4c-5b6a-4978-8a9b-0c1d2e3f4a5b","email":"trader@example.org","roles":["trader"]}`))
		case "/api/auth/login":
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"accessToken":"tok","tokenType":"Bearer","expiresIn":900,"userId":"3f1e2d4c-5b6a-4978-8a9b-0c1d2e3f4a5b","roles":["trader"]}`))
		default:
			http.NotFound(w, r)
		}
	}))
	t.Cleanup(srv.Close)

	c := New(srv.URL)
	user, err := c.Register(context.Background(), "trader@example.org", "correct-horse-battery")
	if err != nil {
		t.Fatal(err)
	}
	if user.UserID != "3f1e2d4c-5b6a-4978-8a9b-0c1d2e3f4a5b" || user.Email != "trader@example.org" {
		t.Fatalf("user %+v", user)
	}
	tok, err := c.Login(context.Background(), "trader@example.org", "correct-horse-battery")
	if err != nil {
		t.Fatal(err)
	}
	if tok.AccessToken != "tok" || tok.TokenType != "Bearer" {
		t.Fatalf("token %+v", tok)
	}
}

func TestNon2xxIsProblem(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/problem+json")
		w.WriteHeader(http.StatusConflict)
		_, _ = w.Write([]byte(`{"type":"urn:pptrade:problem:email-taken","title":"The email is already registered","status":409}`))
	}))
	t.Cleanup(srv.Close)

	_, err := New(srv.URL).Register(context.Background(), "trader@example.org", "correct-horse-battery")
	var problem *ProblemError
	if !errors.As(err, &problem) {
		t.Fatalf("got %T %v", err, err)
	}
	if problem.Type != "urn:pptrade:problem:email-taken" || problem.Title != "The email is already registered" || problem.Status != 409 {
		t.Fatalf("problem %+v", problem)
	}
}

func TestTradingCalls(t *testing.T) {
	var orders int
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") != "Bearer tok" && r.URL.Path != "/api/market/prices/latest" {
			t.Errorf("auth header %q on %s", r.Header.Get("Authorization"), r.URL.Path)
		}
		switch r.URL.Path {
		case "/api/admin/replay/start":
			body, _ := io.ReadAll(r.Body)
			if !strings.Contains(string(body), `"datasetId":"binance-2026-01"`) || !strings.Contains(string(body), `"speed":100`) {
				t.Errorf("start body %s", body)
			}
			_, _ = w.Write([]byte(`{"state":"running","datasetId":"binance-2026-01","speed":100,"positionTsUs":null,"ticksPublished":0,"startedAt":"2026-01-02T14:30:00Z"}`))
		case "/api/market/prices/latest":
			if r.URL.Query().Get("symbols") != "BTCUSDT" {
				t.Errorf("symbols %q", r.URL.RawQuery)
			}
			_, _ = w.Write([]byte(`{"prices":[{"symbol":"BTCUSDT","price":"65432.10987654","tsUs":1767364200000000,"seq":1042,"asOf":"2026-01-02T14:30:00Z"}],"unknown":[]}`))
		case "/api/ledger/orders":
			if r.Header.Get("Idempotency-Key") != "key-12345678" {
				t.Errorf("idempotency %q", r.Header.Get("Idempotency-Key"))
			}
			orders++
			if orders > 1 {
				w.Header().Set("Idempotent-Replayed", "true")
				w.WriteHeader(http.StatusOK)
			} else {
				w.WriteHeader(http.StatusCreated)
			}
			_, _ = w.Write([]byte(`{"id":"9a8b7c6d-5e4f-4a3b-8c2d-1e0f9a8b7c6d","type":"market","symbol":"BTCUSDT","side":"buy","quantity":"0.00100000","limitPrice":null,"status":"filled","reservedCash":null,"reservedQuantity":null,"fill":{"id":"1b2c3d4e-5f6a-4b7c-8d9e-0f1a2b3c4d5e","price":"65477.91235346","quantity":"0.00100000","notional":"6.547792","slippageBps":7,"filledAt":"2026-01-02T14:30:00Z"},"rejectReason":null,"orderVersion":2,"createdAt":"2026-01-02T14:30:00Z","updatedAt":"2026-01-02T14:30:00Z"}`))
		case "/api/ledger/account":
			_, _ = w.Write([]byte(`{"accountId":"3f1e2d4c-5b6a-4978-8a9b-0c1d2e3f4a5b","currency":"USD","cash":"99993.452208","reservedCash":"0.000000","positionsValue":"6.547791","equity":"100000.000000","asOf":"2026-01-02T14:30:00Z"}`))
		case "/api/ledger/positions":
			_, _ = w.Write([]byte(`{"items":[{"symbol":"BTCUSDT","quantity":"0.00100000","reservedQuantity":"0.00000000","availableQuantity":"0.00100000","averageCost":"65477.91235346","marketPrice":"65432.10987654","marketValue":"6.547791","unrealizedPnl":"-0.000001"}],"asOf":"2026-01-02T14:30:00Z"}`))
		default:
			http.NotFound(w, r)
		}
	}))
	t.Cleanup(srv.Close)

	c := New(srv.URL)
	ctx := context.Background()
	status, err := c.StartReplay(ctx, "tok", "binance-2026-01", 100)
	if err != nil || status.State != "running" || status.Speed != 100 {
		t.Fatalf("status %+v %v", status, err)
	}
	prices, err := c.LatestPrices(ctx, "BTCUSDT")
	if err != nil || len(prices.Prices) != 1 || prices.Prices[0].Price != "65432.10987654" {
		t.Fatalf("prices %+v %v", prices, err)
	}
	first, err := c.PlaceMarketOrder(ctx, "tok", "key-12345678", "BTCUSDT", "buy", "0.00100000")
	if err != nil || first.Replayed || first.Order.Fill == nil || first.Order.Fill.Price != "65477.91235346" {
		t.Fatalf("first %+v %v", first, err)
	}
	second, err := c.PlaceMarketOrder(ctx, "tok", "key-12345678", "BTCUSDT", "buy", "0.00100000")
	if err != nil || !second.Replayed || second.Order.ID != first.Order.ID {
		t.Fatalf("second %+v %v", second, err)
	}
	acct, err := c.Account(ctx, "tok")
	if err != nil || acct.Cash != "99993.452208" {
		t.Fatalf("account %+v %v", acct, err)
	}
	pos, err := c.Positions(ctx, "tok")
	if err != nil || len(pos.Items) != 1 || pos.Items[0].Quantity != "0.00100000" {
		t.Fatalf("positions %+v %v", pos, err)
	}
}

func TestPlaceOrderReplayHeader(t *testing.T) {
	var calls int
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		calls++
		if calls == 1 {
			w.WriteHeader(http.StatusCreated)
		} else {
			w.Header().Set("Idempotent-Replayed", "true")
		}
		_, _ = w.Write([]byte(`{"id":"9a8b7c6d-5e4f-4a3b-8c2d-1e0f9a8b7c6d","type":"market","symbol":"BTCUSDT","side":"buy","quantity":"0.00100000","limitPrice":null,"status":"filled","reservedCash":null,"reservedQuantity":null,"fill":{"id":"1b2c3d4e-5f6a-4b7c-8d9e-0f1a2b3c4d5e","price":"1.00000000","quantity":"0.00100000","notional":"0.001000","slippageBps":0,"filledAt":"2026-01-02T14:30:00Z"},"rejectReason":null,"orderVersion":2,"createdAt":"2026-01-02T14:30:00Z","updatedAt":"2026-01-02T14:30:00Z"}`))
	}))
	t.Cleanup(srv.Close)
	c := New(srv.URL)
	first, err := c.PlaceMarketOrder(context.Background(), "tok", "key-12345678", "BTCUSDT", "buy", "0.00100000")
	if err != nil || first.Replayed {
		t.Fatalf("first %+v %v", first, err)
	}
	second, err := c.PlaceMarketOrder(context.Background(), "tok", "key-12345678", "BTCUSDT", "buy", "0.00100000")
	if err != nil || !second.Replayed {
		t.Fatalf("second %+v %v", second, err)
	}
}
