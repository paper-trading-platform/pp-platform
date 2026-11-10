// Package client is a thin HTTP client for the smoke-test calls.
// Paths and bodies follow contracts/openapi (E0.5). A non-2xx response is a
// *ProblemError carrying the problem type, title and HTTP status.
package client

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"
)

type Client struct {
	base string
	http *http.Client
}

func New(baseURL string) *Client {
	return &Client{
		base: strings.TrimRight(baseURL, "/"),
		http: &http.Client{Timeout: 15 * time.Second},
	}
}

type ProblemError struct {
	Type   string `json:"type"`
	Title  string `json:"title"`
	Status int    `json:"status"`
}

func (e *ProblemError) Error() string {
	if e.Type == "" && e.Title == "" {
		return fmt.Sprintf("http %d", e.Status)
	}
	return fmt.Sprintf("%s: %s (%d)", e.Type, e.Title, e.Status)
}

type User struct {
	UserID string   `json:"userId"`
	Email  string   `json:"email"`
	Roles  []string `json:"roles"`
}

type Token struct {
	AccessToken string   `json:"accessToken"`
	TokenType   string   `json:"tokenType"`
	ExpiresIn   int      `json:"expiresIn"`
	UserID      string   `json:"userId"`
	Roles       []string `json:"roles"`
}

type ReplayStatus struct {
	State          string  `json:"state"`
	DatasetID      *string `json:"datasetId"`
	Speed          int     `json:"speed"`
	PositionTsUs   *int64  `json:"positionTsUs"`
	TicksPublished int64   `json:"ticksPublished"`
	StartedAt      *string `json:"startedAt"`
}

type LatestPrice struct {
	Symbol string `json:"symbol"`
	Price  string `json:"price"`
	TsUs   int64  `json:"tsUs"`
	Seq    int64  `json:"seq"`
	AsOf   string `json:"asOf"`
}

type LatestPrices struct {
	Prices  []LatestPrice `json:"prices"`
	Unknown []string      `json:"unknown"`
}

type Fill struct {
	ID          string `json:"id"`
	Price       string `json:"price"`
	Quantity    string `json:"quantity"`
	Notional    string `json:"notional"`
	SlippageBps int    `json:"slippageBps"`
	FilledAt    string `json:"filledAt"`
}

type Order struct {
	ID       string `json:"id"`
	Type     string `json:"type"`
	Symbol   string `json:"symbol"`
	Side     string `json:"side"`
	Quantity string `json:"quantity"`
	Status   string `json:"status"`
	Fill     *Fill  `json:"fill"`
}

type PlaceResult struct {
	Order    Order
	Replayed bool
}

type Account struct {
	AccountID      string `json:"accountId"`
	Currency       string `json:"currency"`
	Cash           string `json:"cash"`
	ReservedCash   string `json:"reservedCash"`
	PositionsValue string `json:"positionsValue"`
	Equity         string `json:"equity"`
	AsOf           string `json:"asOf"`
}

type Position struct {
	Symbol   string `json:"symbol"`
	Quantity string `json:"quantity"`
}

type PositionList struct {
	Items []Position `json:"items"`
	AsOf  string     `json:"asOf"`
}

func (c *Client) Register(ctx context.Context, email, password string) (User, error) {
	var user User
	_, err := c.do(ctx, http.MethodPost, "/api/auth/register", "", "",
		credentials{Email: email, Password: password}, &user, only(http.StatusCreated))
	return user, err
}

func (c *Client) Login(ctx context.Context, email, password string) (Token, error) {
	var tok Token
	_, err := c.do(ctx, http.MethodPost, "/api/auth/login", "", "",
		credentials{Email: email, Password: password}, &tok, only(http.StatusOK))
	return tok, err
}

func (c *Client) StartReplay(ctx context.Context, token, datasetID string, speed int) (ReplayStatus, error) {
	var status ReplayStatus
	_, err := c.do(ctx, http.MethodPost, "/api/admin/replay/start", token, "",
		startRequest{DatasetID: datasetID, Speed: speed}, &status, only(http.StatusOK))
	return status, err
}

func (c *Client) LatestPrices(ctx context.Context, symbols string) (LatestPrices, error) {
	q := url.Values{}
	q.Set("symbols", symbols)
	var prices LatestPrices
	_, err := c.do(ctx, http.MethodGet, "/api/market/prices/latest?"+q.Encode(), "", "", nil, &prices, only(http.StatusOK))
	return prices, err
}

func (c *Client) PlaceMarketOrder(ctx context.Context, token, idempotencyKey, symbol, side, quantity string) (PlaceResult, error) {
	var order Order
	resp, err := c.do(ctx, http.MethodPost, "/api/ledger/orders", token, idempotencyKey,
		marketOrder{Type: "market", Symbol: symbol, Side: side, Quantity: quantity}, &order,
		only(http.StatusOK, http.StatusCreated))
	if err != nil {
		return PlaceResult{}, err
	}
	return PlaceResult{
		Order:    order,
		Replayed: strings.EqualFold(resp.Header.Get("Idempotent-Replayed"), "true"),
	}, nil
}

func (c *Client) Account(ctx context.Context, token string) (Account, error) {
	var acct Account
	_, err := c.do(ctx, http.MethodGet, "/api/ledger/account", token, "", nil, &acct, only(http.StatusOK))
	return acct, err
}

func (c *Client) Positions(ctx context.Context, token string) (PositionList, error) {
	var list PositionList
	_, err := c.do(ctx, http.MethodGet, "/api/ledger/positions", token, "", nil, &list, only(http.StatusOK))
	return list, err
}

type credentials struct {
	Email    string `json:"email"`
	Password string `json:"password"`
}

type startRequest struct {
	DatasetID string `json:"datasetId"`
	Speed     int    `json:"speed"`
}

type marketOrder struct {
	Type     string `json:"type"`
	Symbol   string `json:"symbol"`
	Side     string `json:"side"`
	Quantity string `json:"quantity"`
}

func only(codes ...int) map[int]struct{} {
	m := make(map[int]struct{}, len(codes))
	for _, code := range codes {
		m[code] = struct{}{}
	}
	return m
}

func (c *Client) do(ctx context.Context, method, path, token, idem string, in, out any, ok map[int]struct{}) (*http.Response, error) {
	var body io.Reader
	if in != nil {
		raw, err := json.Marshal(in)
		if err != nil {
			return nil, fmt.Errorf("%s %s: %w", method, path, err)
		}
		body = bytes.NewReader(raw)
	}
	req, err := http.NewRequestWithContext(ctx, method, c.base+path, body)
	if err != nil {
		return nil, fmt.Errorf("%s %s: %w", method, path, err)
	}
	if in != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	if idem != "" {
		req.Header.Set("Idempotency-Key", idem)
	}
	resp, err := c.http.Do(req)
	if err != nil {
		return nil, fmt.Errorf("%s %s: %w", method, path, err)
	}
	if _, pass := ok[resp.StatusCode]; !pass {
		defer resp.Body.Close()
		return nil, problemFrom(resp)
	}
	if out != nil {
		defer resp.Body.Close()
		if err := json.NewDecoder(resp.Body).Decode(out); err != nil {
			return nil, fmt.Errorf("%s %s: decode: %w", method, path, err)
		}
	} else {
		resp.Body.Close()
	}
	return resp, nil
}

func problemFrom(resp *http.Response) error {
	raw, _ := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	var problem ProblemError
	_ = json.Unmarshal(raw, &problem)
	problem.Status = resp.StatusCode
	return &problem
}
