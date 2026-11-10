package decimal

import "testing"

// E6.3 example table, raw units. Buy rounds up and sell rounds down (ADR-010).
func TestExampleNotional(t *testing.T) {
	cases := []struct {
		name       string
		price, qty int64
		buy, sell  int64
		priceText  string
		qtyText    string
		buyText    string
		sellText   string
	}{
		{
			name: "exact, small", price: 10000000000000, qty: 1, buy: 1000, sell: 1000,
			priceText: "100000.00000000", qtyText: "0.00000001", buyText: "0.001000", sellText: "0.001000",
		},
		{
			name: "smallest possible", price: 1, qty: 1, buy: 1, sell: 0,
			priceText: "0.00000001", qtyText: "0.00000001", buyText: "0.000001", sellText: "0.000000",
		},
		{
			name: "typical BTC-like", price: 6543210987654, qty: 12345678, buy: 8078037594, sell: 8078037593,
			priceText: "65432.10987654", qtyText: "0.12345678", buyText: "8078.037594", sellText: "8078.037593",
		},
		{
			name: "whole units", price: 10000000000, qty: 100000000, buy: 100000000, sell: 100000000,
			priceText: "100.00000000", qtyText: "1.00000000", buyText: "100.000000", sellText: "100.000000",
		},
		{
			name: "repeating fraction", price: 300000000, qty: 33333333, buy: 1000000, sell: 999999,
			priceText: "3.00000000", qtyText: "0.33333333", buyText: "1.000000", sellText: "0.999999",
		},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			t.Parallel()
			buy, err := BuyNotional(tc.price, tc.qty)
			if err != nil {
				t.Fatal(err)
			}
			if buy != tc.buy {
				t.Fatalf("buy notional = %d, want %d", buy, tc.buy)
			}
			sell, err := SellNotional(tc.price, tc.qty)
			if err != nil {
				t.Fatal(err)
			}
			if sell != tc.sell {
				t.Fatalf("sell notional = %d, want %d", sell, tc.sell)
			}
			price, err := ParsePrice(tc.priceText)
			if err != nil || price != tc.price {
				t.Fatalf("ParsePrice(%q) = %d, %v", tc.priceText, price, err)
			}
			qty, err := ParseQty(tc.qtyText)
			if err != nil || qty != tc.qty {
				t.Fatalf("ParseQty(%q) = %d, %v", tc.qtyText, qty, err)
			}
			if got, err := FormatPrice(tc.price); err != nil || got != tc.priceText {
				t.Fatalf("FormatPrice = %q, %v", got, err)
			}
			if got, err := FormatQty(tc.qty); err != nil || got != tc.qtyText {
				t.Fatalf("FormatQty = %q, %v", got, err)
			}
			if got, err := FormatCash(tc.buy); err != nil || got != tc.buyText {
				t.Fatalf("FormatCash(buy) = %q, %v", got, err)
			}
			if got, err := FormatCash(tc.sell); err != nil || got != tc.sellText {
				t.Fatalf("FormatCash(sell) = %q, %v", got, err)
			}
		})
	}
}

func TestParseAcceptsFewerDecimals(t *testing.T) {
	price, err := ParsePrice("100")
	if err != nil || price != 10000000000 {
		t.Fatalf("ParsePrice(100) = %d, %v", price, err)
	}
	cash, err := ParseCash("1.5")
	if err != nil || cash != 1500000 {
		t.Fatalf("ParseCash(1.5) = %d, %v", cash, err)
	}
}

func TestParseRejectsExtraDecimals(t *testing.T) {
	if _, err := ParsePrice("1.000000001"); err == nil {
		t.Fatal("price with 9 decimals was accepted")
	}
	if _, err := ParseQty("1.123456789"); err == nil {
		t.Fatal("quantity with 9 decimals was accepted")
	}
	if _, err := ParseCash("1.0000001"); err == nil {
		t.Fatal("cash with 7 decimals was accepted")
	}
}

func TestParseRejectsNonCanonical(t *testing.T) {
	for _, s := range []string{"01.00000000", "1.", "1e-8", "1.00000000 ", "+1.00000000", ""} {
		if _, err := ParsePrice(s); err == nil {
			t.Fatalf("ParsePrice(%q) was accepted", s)
		}
	}
	if _, err := ParsePrice("-1.00000000"); err == nil {
		t.Fatal("negative price was accepted")
	}
	if _, err := ParseCash("01.000000"); err == nil {
		t.Fatal("leading zero cash was accepted")
	}
}

func TestParseCashSign(t *testing.T) {
	v, err := ParseCash("-1.500000")
	if err != nil || v != -1500000 {
		t.Fatalf("ParseCash = %d, %v", v, err)
	}
	got, err := FormatCash(-1500000)
	if err != nil || got != "-1.500000" {
		t.Fatalf("FormatCash = %q, %v", got, err)
	}
	zero, err := FormatCash(0)
	if err != nil || zero != "0.000000" {
		t.Fatalf("FormatCash(0) = %q, %v", zero, err)
	}
}

func TestNotionalRejectsNegative(t *testing.T) {
	if _, err := BuyNotional(-1, 1); err == nil {
		t.Fatal("negative price was accepted")
	}
	if _, err := SellNotional(1, -1); err == nil {
		t.Fatal("negative quantity was accepted")
	}
}

func TestExpectedCashAfterBuy(t *testing.T) {
	const before int64 = 100000000000 // 100000.000000
	got, err := ExpectedCashAfterBuy(before, 6543210987654, 12345678)
	if err != nil {
		t.Fatal(err)
	}
	const want int64 = 100000000000 - 8078037594
	if got != want {
		t.Fatalf("cash after buy = %d, want %d", got, want)
	}
	ok, err := CashMatchesBuy(before, got, 6543210987654, 12345678)
	if err != nil || !ok {
		t.Fatalf("CashMatchesBuy = %v, %v", ok, err)
	}
	ok, err = CashMatchesBuy(before, got+1, 6543210987654, 12345678)
	if err != nil || ok {
		t.Fatal("one micro-USD off matched the expected cash")
	}
}
