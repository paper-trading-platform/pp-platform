//go:build e2e

package smoke

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"fmt"
	"testing"
	"time"

	"pptrade/tools/e2e-smoke/internal/client"
	"pptrade/tools/e2e-smoke/internal/config"
	"pptrade/tools/e2e-smoke/internal/decimal"
)

// Order quantity is small (0.001) so a later live run moves little cash.
const orderQty = "0.00100000"

func TestSmoke(t *testing.T) {
	cfg, err := config.FromEnv()
	if err != nil {
		t.Fatal(err)
	}
	c := client.New(cfg.BaseURL)
	ctx := context.Background()

	email, err := randomEmail()
	if err != nil {
		t.Fatal(err)
	}
	password, err := randomSecret()
	if err != nil {
		t.Fatal(err)
	}

	var userToken string
	if !step(t, 1, "register", func() error {
		_, err := c.Register(ctx, email, password)
		return err
	}) {
		return
	}
	if !step(t, 2, "login", func() error {
		tok, err := c.Login(ctx, email, password)
		if err != nil {
			return err
		}
		if tok.AccessToken == "" {
			return fmt.Errorf("empty access token")
		}
		userToken = tok.AccessToken
		return nil
	}) {
		return
	}
	if !step(t, 3, "replay", func() error {
		admin, err := c.Login(ctx, cfg.AdminEmail, cfg.AdminPassword)
		if err != nil {
			return err
		}
		status, err := c.StartReplay(ctx, admin.AccessToken, cfg.Dataset, 100)
		if err != nil {
			return err
		}
		if status.State != "running" {
			return fmt.Errorf("state %q, want running", status.State)
		}
		if status.Speed != 100 {
			return fmt.Errorf("speed %d, want 100", status.Speed)
		}
		return nil
	}) {
		return
	}
	if !step(t, 4, "price", func() error {
		return waitForPrice(ctx, c, cfg.Symbol)
	}) {
		return
	}

	key, err := randomUUID()
	if err != nil {
		t.Fatal(err)
	}
	var before string
	var placed client.PlaceResult
	if !step(t, 5, "buy", func() error {
		acct, err := c.Account(ctx, userToken)
		if err != nil {
			return fmt.Errorf("cash before the order: %w", err)
		}
		before = acct.Cash
		placed, err = c.PlaceMarketOrder(ctx, userToken, key, cfg.Symbol, "buy", orderQty)
		if err != nil {
			return err
		}
		if placed.Replayed {
			return fmt.Errorf("the first submit was marked replayed")
		}
		if placed.Order.Status != "filled" || placed.Order.Fill == nil {
			return fmt.Errorf("status %q, want a filled order", placed.Order.Status)
		}
		return nil
	}) {
		return
	}
	if !step(t, 6, "retry", func() error {
		again, err := c.PlaceMarketOrder(ctx, userToken, key, cfg.Symbol, "buy", orderQty)
		if err != nil {
			return err
		}
		if !again.Replayed {
			return fmt.Errorf("Idempotent-Replayed was not true")
		}
		if again.Order.ID != placed.Order.ID {
			return fmt.Errorf("order id %s, want %s", again.Order.ID, placed.Order.ID)
		}
		if again.Order.Fill == nil || placed.Order.Fill == nil ||
			again.Order.Fill.Price != placed.Order.Fill.Price ||
			again.Order.Fill.Quantity != placed.Order.Fill.Quantity ||
			again.Order.Fill.Notional != placed.Order.Fill.Notional {
			return fmt.Errorf("replayed fill differs from the first response")
		}
		return nil
	}) {
		return
	}
	step(t, 7, "portfolio", func() error {
		return checkPortfolio(ctx, c, userToken, cfg.Symbol, before, placed.Order)
	})
}

func waitForPrice(ctx context.Context, c *client.Client, symbol string) error {
	pctx, cancel := context.WithTimeout(ctx, 30*time.Second)
	defer cancel()
	var last error
	for {
		prices, err := c.LatestPrices(pctx, symbol)
		if err != nil {
			last = err
		} else {
			for _, p := range prices.Prices {
				if p.Symbol != symbol || p.Price == "" {
					continue
				}
				if _, err := decimal.ParsePrice(p.Price); err != nil {
					return fmt.Errorf("price %q: %w", p.Price, err)
				}
				return nil
			}
			last = fmt.Errorf("no price for %s yet", symbol)
		}
		if pctx.Err() != nil {
			return fmt.Errorf("timeout 30s: %v", last)
		}
		timer := time.NewTimer(200 * time.Millisecond)
		select {
		case <-pctx.Done():
			timer.Stop()
			return fmt.Errorf("timeout 30s: %v", last)
		case <-timer.C:
		}
	}
}

func checkPortfolio(ctx context.Context, c *client.Client, token, symbol, before string, order client.Order) error {
	acct, err := c.Account(ctx, token)
	if err != nil {
		return err
	}
	positions, err := c.Positions(ctx, token)
	if err != nil {
		return err
	}
	var gotQtyText string
	for _, item := range positions.Items {
		if item.Symbol == symbol {
			gotQtyText = item.Quantity
			break
		}
	}
	if gotQtyText == "" {
		return fmt.Errorf("no position for %s", symbol)
	}
	gotQty, err := decimal.ParseQty(gotQtyText)
	if err != nil {
		return err
	}
	wantQty, err := decimal.ParseQty(orderQty)
	if err != nil {
		return err
	}
	orderQtyUnits, err := decimal.ParseQty(order.Quantity)
	if err != nil {
		return err
	}
	if order.Fill == nil {
		return fmt.Errorf("filled order has no fill")
	}
	fillQty, err := decimal.ParseQty(order.Fill.Quantity)
	if err != nil {
		return err
	}
	if gotQty != wantQty || gotQty != orderQtyUnits || gotQty != fillQty {
		return fmt.Errorf("quantity %s, want %s (order %s, fill %s)", gotQtyText, orderQty, order.Quantity, order.Fill.Quantity)
	}
	beforeUnits, err := decimal.ParseCash(before)
	if err != nil {
		return err
	}
	afterUnits, err := decimal.ParseCash(acct.Cash)
	if err != nil {
		return err
	}
	fillPrice, err := decimal.ParsePrice(order.Fill.Price)
	if err != nil {
		return err
	}
	ok, err := decimal.CashMatchesBuy(beforeUnits, afterUnits, fillPrice, fillQty)
	if err != nil {
		return err
	}
	if !ok {
		want, wantErr := decimal.ExpectedCashAfterBuy(beforeUnits, fillPrice, fillQty)
		if wantErr != nil {
			return fmt.Errorf("cash %s did not fall by the buy notional of fill price %s", acct.Cash, order.Fill.Price)
		}
		wantText, _ := decimal.FormatCash(want)
		return fmt.Errorf("cash %s, want %s from fill price %s", acct.Cash, wantText, order.Fill.Price)
	}
	return nil
}

func step(t *testing.T, n int, name string, fn func() error) bool {
	t.Helper()
	if err := fn(); err != nil {
		t.Fatalf("STEP %d %s: %s", n, name, err.Error())
		return false
	}
	t.Logf("STEP %d %s: ok", n, name)
	return true
}

func randomEmail() (string, error) {
	id, err := randomUUID()
	if err != nil {
		return "", err
	}
	return "e2e-" + id + "@example.com", nil
}

func randomSecret() (string, error) {
	var b [16]byte
	if _, err := rand.Read(b[:]); err != nil {
		return "", err
	}
	return hex.EncodeToString(b[:]), nil
}

func randomUUID() (string, error) {
	var b [16]byte
	if _, err := rand.Read(b[:]); err != nil {
		return "", err
	}
	b[6] = (b[6] & 0x0f) | 0x40
	b[8] = (b[8] & 0x3f) | 0x80
	return fmt.Sprintf("%x-%x-%x-%x-%x", b[0:4], b[4:6], b[6:8], b[8:10], b[10:16]), nil
}
