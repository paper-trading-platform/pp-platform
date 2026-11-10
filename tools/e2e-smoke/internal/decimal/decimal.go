// Package decimal parses fixed-scale money strings into int64 and rounds a
// notional against the trader (ADR-010). The product uses math/big so it
// does not wrap. Scales: price and quantity 8, cash 6.
package decimal

import (
	"fmt"
	"math/big"
	"strings"
)

const (
	priceScale = 8
	cashScale  = 6
	// price × quantity is scale 16; micro-USD is scale 6, so divide by 10^10.
	notionalDivisor int64 = 10_000_000_000
)

func ParsePrice(s string) (int64, error) { return parseFixed(s, priceScale, false, 11) }
func ParseQty(s string) (int64, error)   { return parseFixed(s, priceScale, false, 11) }
func ParseCash(s string) (int64, error)  { return parseFixed(s, cashScale, true, 13) }

func FormatPrice(v int64) (string, error) {
	if v < 0 {
		return "", fmt.Errorf("price must be >= 0")
	}
	return formatFixed(v, priceScale), nil
}

func FormatQty(v int64) (string, error) {
	if v < 0 {
		return "", fmt.Errorf("quantity must be >= 0")
	}
	return formatFixed(v, priceScale), nil
}

func FormatCash(v int64) (string, error) {
	return formatFixed(v, cashScale), nil
}

// BuyNotional is price × quantity in micro-USD, rounded up.
func BuyNotional(price, qty int64) (int64, error) {
	prod, err := product(price, qty)
	if err != nil {
		return 0, err
	}
	quo, rem := new(big.Int).QuoRem(prod, big.NewInt(notionalDivisor), new(big.Int))
	if rem.Sign() > 0 {
		quo.Add(quo, big.NewInt(1))
	}
	return int64From(quo)
}

// SellNotional is price × quantity in micro-USD, rounded down.
func SellNotional(price, qty int64) (int64, error) {
	prod, err := product(price, qty)
	if err != nil {
		return 0, err
	}
	quo := new(big.Int).Quo(prod, big.NewInt(notionalDivisor))
	return int64From(quo)
}

// ExpectedCashAfterBuy is the cash balance after paying the buy notional.
func ExpectedCashAfterBuy(before, price, qty int64) (int64, error) {
	n, err := BuyNotional(price, qty)
	if err != nil {
		return 0, err
	}
	return int64From(new(big.Int).Sub(big.NewInt(before), big.NewInt(n)))
}

// CashMatchesBuy reports whether cash fell by exactly the buy notional of the
// fill. One micro-USD either way is not a match.
func CashMatchesBuy(before, after, price, qty int64) (bool, error) {
	n, err := BuyNotional(price, qty)
	if err != nil {
		return false, err
	}
	delta := new(big.Int).Sub(big.NewInt(before), big.NewInt(after))
	return delta.Cmp(big.NewInt(n)) == 0, nil
}

func product(price, qty int64) (*big.Int, error) {
	if price < 0 || qty < 0 {
		return nil, fmt.Errorf("price and quantity must be >= 0")
	}
	return new(big.Int).Mul(big.NewInt(price), big.NewInt(qty)), nil
}

func parseFixed(s string, scale int, allowNeg bool, maxIntDigits int) (int64, error) {
	if s == "" {
		return 0, fmt.Errorf("empty decimal")
	}
	if strings.ContainsAny(s, "eE+ \t") {
		return 0, fmt.Errorf("invalid decimal %q", s)
	}
	neg := false
	if s[0] == '-' {
		if !allowNeg {
			return 0, fmt.Errorf("negative value is not allowed")
		}
		neg = true
		s = s[1:]
		if s == "" {
			return 0, fmt.Errorf("empty decimal")
		}
	}
	intPart, frac, dotted := strings.Cut(s, ".")
	if dotted {
		if frac == "" || strings.Contains(frac, ".") {
			return 0, fmt.Errorf("invalid decimal %q", s)
		}
		if len(frac) > scale {
			return 0, fmt.Errorf("too many decimal places")
		}
	}
	if intPart == "" || !allDigits(intPart) || !allDigits(frac) {
		return 0, fmt.Errorf("invalid decimal %q", s)
	}
	if len(intPart) > 1 && intPart[0] == '0' {
		return 0, fmt.Errorf("leading zero in %q", s)
	}
	if len(intPart) > maxIntDigits {
		return 0, fmt.Errorf("too many integer digits")
	}
	for len(frac) < scale {
		frac += "0"
	}
	n := new(big.Int)
	if _, ok := n.SetString(intPart+frac, 10); !ok {
		return 0, fmt.Errorf("invalid decimal %q", s)
	}
	if neg {
		n.Neg(n)
	}
	return int64From(n)
}

func formatFixed(v int64, scale int) string {
	n := big.NewInt(v)
	neg := n.Sign() < 0
	n.Abs(n)
	pow := new(big.Int).Exp(big.NewInt(10), big.NewInt(int64(scale)), nil)
	intPart, frac := new(big.Int).QuoRem(n, pow, new(big.Int))
	sign := ""
	if neg {
		sign = "-"
	}
	return fmt.Sprintf("%s%s.%0*d", sign, intPart.String(), scale, frac.Int64())
}

func int64From(n *big.Int) (int64, error) {
	if !n.IsInt64() {
		return 0, fmt.Errorf("value does not fit in int64")
	}
	return n.Int64(), nil
}

func allDigits(s string) bool {
	for _, c := range s {
		if c < '0' || c > '9' {
			return false
		}
	}
	return true
}
