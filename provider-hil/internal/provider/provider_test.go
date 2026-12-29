package provider

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/hashicorp/terraform-plugin-framework/providerserver"
	"github.com/hashicorp/terraform-plugin-go/tfprotov6"
	"github.com/hashicorp/terraform-plugin-testing/helper/resource"
)

// fakeLab is an in-memory controller: a reservation is active on its second read.
type fakeLab struct {
	mu    sync.Mutex
	items map[string]*reservation
	reads map[string]int
	next  int
}

func (f *fakeLab) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if r.Header.Get("Authorization") != "Bearer test" {
		w.WriteHeader(http.StatusUnauthorized)
		return
	}
	if r.Method == http.MethodPost {
		var in reservation
		_ = json.NewDecoder(r.Body).Decode(&in)
		f.next++
		in.ID, in.Status = fmt.Sprintf("rsv-%d", f.next), "pending"
		in.ConsoleURL = "tcp://lab:4001"
		f.items[in.ID] = &in
		w.WriteHeader(http.StatusAccepted)
		_ = json.NewEncoder(w).Encode(in)
		return
	}
	id := strings.TrimPrefix(r.URL.Path, "/v1/reservations/")
	item, ok := f.items[id]
	if !ok {
		w.WriteHeader(http.StatusNotFound)
		return
	}
	switch r.Method {
	case http.MethodGet:
		if f.reads[id]++; f.reads[id] > 1 {
			item.Status = "active"
		}
	case http.MethodPatch:
		var in reservation
		_ = json.NewDecoder(r.Body).Decode(&in)
		item.Owner, item.Purpose = in.Owner, in.Purpose
	case http.MethodDelete:
		delete(f.items, id)
		w.WriteHeader(http.StatusNoContent)
		return
	}
	_ = json.NewEncoder(w).Encode(item)
}

func startLab(t *testing.T) (*fakeLab, *httptest.Server) {
	lab := &fakeLab{items: map[string]*reservation{}, reads: map[string]int{}}
	srv := httptest.NewServer(lab)
	t.Cleanup(srv.Close)
	return lab, srv
}

func TestWaitActivePolls(t *testing.T) {
	lab, srv := startLab(t)
	lab.items["rsv-9"] = &reservation{ID: "rsv-9", Status: "pending"}
	c := newClient(srv.URL, "test")
	c.poll = time.Millisecond
	got, err := c.waitActive(context.Background(), "rsv-9")
	if err != nil || got.Status != "active" {
		t.Fatalf("got %+v, %v", got, err)
	}
}

func TestWaitActiveHonorsCancellation(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte(`{"id":"x","status":"pending"}`))
	}))
	defer srv.Close()
	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Millisecond)
	defer cancel()
	c := newClient(srv.URL, "test")
	c.poll = time.Millisecond
	if _, err := c.waitActive(ctx, "x"); err == nil {
		t.Fatal("expected a timeout error")
	}
}

// TestAccReservation runs real tofu commands. It needs TF_ACC=1 and
// TF_ACC_TERRAFORM_PATH pointing to the tofu binary.
func TestAccReservation(t *testing.T) {
	lab, srv := startLab(t)
	cfg := func(board, owner string) string {
		return fmt.Sprintf(`
provider "hil" {
  endpoint = %q
  token    = "test"
}
resource "hil_board_reservation" "t" {
  board = %q
  owner = %q
}`, srv.URL, board, owner)
	}
	const addr = "hil_board_reservation.t"
	resource.Test(t, resource.TestCase{
		ProtoV6ProviderFactories: map[string]func() (tfprotov6.ProviderServer, error){
			"hil": providerserver.NewProtocol6WithError(New("test")()),
		},
		Steps: []resource.TestStep{
			{Config: cfg("imx8mp-01", "ci"), Check: resource.TestCheckResourceAttr(addr, "id", "rsv-1")},
			{Config: cfg("imx8mp-01", "kernel"), Check: resource.ComposeTestCheckFunc(
				resource.TestCheckResourceAttr(addr, "id", "rsv-1"),
				resource.TestCheckResourceAttr(addr, "owner", "kernel"))},
			{ResourceName: addr, ImportState: true, ImportStateVerify: true},
			{Config: cfg("imx8mp-02", "kernel"), Check: resource.TestCheckResourceAttr(addr, "id", "rsv-2")},
		},
	})
	if len(lab.items) != 0 {
		t.Fatalf("leaked reservations: %v", lab.items)
	}
}
