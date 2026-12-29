package provider

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"time"
)

var errNotFound = errors.New("not found")

const maxResponse = 1 << 20

type client struct {
	endpoint string
	token    string
	http     *http.Client
	poll     time.Duration
}

type board struct {
	Name string `json:"name"`
	Arch string `json:"arch"`
	Rack string `json:"rack"`
}

type reservation struct {
	ID         string `json:"id,omitempty"`
	Board      string `json:"board,omitempty"`
	Owner      string `json:"owner"`
	Purpose    string `json:"purpose"`
	ConsoleURL string `json:"console_url,omitempty"`
	Status     string `json:"status,omitempty"`
}

func newClient(endpoint, token string) *client {
	return &client{
		endpoint: strings.TrimRight(endpoint, "/"),
		token:    token,
		http:     &http.Client{Timeout: 15 * time.Second},
		poll:     500 * time.Millisecond,
	}
}

func (c *client) do(ctx context.Context, method, path string, in, out any) error {
	var body io.Reader
	if in != nil {
		raw, err := json.Marshal(in)
		if err != nil {
			return err
		}
		body = bytes.NewReader(raw)
	}
	req, err := http.NewRequestWithContext(ctx, method, c.endpoint+path, body)
	if err != nil {
		return err
	}
	req.Header.Set("Authorization", "Bearer "+c.token)
	req.Header.Set("Content-Type", "application/json")

	resp, err := c.http.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	raw, err := io.ReadAll(io.LimitReader(resp.Body, maxResponse))
	if err != nil {
		return err
	}
	if resp.StatusCode == http.StatusNotFound {
		return errNotFound
	}
	if resp.StatusCode >= 300 {
		return fmt.Errorf("%s %s: HTTP %d: %s", method, path, resp.StatusCode, bytes.TrimSpace(raw))
	}
	if out == nil || len(raw) == 0 {
		return nil
	}
	return json.Unmarshal(raw, out)
}

func reservationPath(id string) string { return "/v1/reservations/" + url.PathEscape(id) }

func (c *client) get(ctx context.Context, id string) (r reservation, err error) {
	err = c.do(ctx, http.MethodGet, reservationPath(id), nil, &r)
	return r, err
}

// waitActive polls until the reservation is active or the context ends.
func (c *client) waitActive(ctx context.Context, id string) (reservation, error) {
	tick := time.NewTicker(c.poll)
	defer tick.Stop()
	for {
		r, err := c.get(ctx, id)
		if err != nil || r.Status == "active" {
			return r, err
		}
		select {
		case <-ctx.Done():
			return r, fmt.Errorf("reservation %s is still %q: %w", id, r.Status, ctx.Err())
		case <-tick.C:
		}
	}
}
