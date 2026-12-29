package provider

import (
	"context"
	"errors"
	"net/http"
	"time"

	"github.com/hashicorp/terraform-plugin-framework/path"
	"github.com/hashicorp/terraform-plugin-framework/resource"
	"github.com/hashicorp/terraform-plugin-framework/resource/schema"
	"github.com/hashicorp/terraform-plugin-framework/resource/schema/planmodifier"
	"github.com/hashicorp/terraform-plugin-framework/resource/schema/stringdefault"
	"github.com/hashicorp/terraform-plugin-framework/resource/schema/stringplanmodifier"
	"github.com/hashicorp/terraform-plugin-framework/types"
	"github.com/hashicorp/terraform-plugin-log/tflog"
)

const createTimeout = 2 * time.Minute

var (
	_ resource.ResourceWithConfigure   = &reservationResource{}
	_ resource.ResourceWithImportState = &reservationResource{}
)

type reservationResource struct{ client *client }

type reservationModel struct {
	ID         types.String `tfsdk:"id"`
	Board      types.String `tfsdk:"board"`
	Owner      types.String `tfsdk:"owner"`
	Purpose    types.String `tfsdk:"purpose"`
	ConsoleURL types.String `tfsdk:"console_url"`
}

func newReservationResource() resource.Resource { return &reservationResource{} }

func (r *reservationResource) Metadata(_ context.Context, req resource.MetadataRequest, resp *resource.MetadataResponse) {
	resp.TypeName = req.ProviderTypeName + "_board_reservation"
}

func (r *reservationResource) Schema(_ context.Context, _ resource.SchemaRequest, resp *resource.SchemaResponse) {
	stable := []planmodifier.String{stringplanmodifier.UseStateForUnknown()}
	resp.Schema = schema.Schema{
		Description: "Exclusive lease on one lab board.",
		Attributes: map[string]schema.Attribute{
			"id": schema.StringAttribute{Computed: true, PlanModifiers: stable},
			"board": schema.StringAttribute{
				Required:      true,
				Description:   "Board name. Changing it replaces the reservation.",
				PlanModifiers: []planmodifier.String{stringplanmodifier.RequiresReplace()},
			},
			"owner": schema.StringAttribute{Required: true, Description: "Team or job that holds the board."},
			"purpose": schema.StringAttribute{
				Optional: true, Computed: true, Default: stringdefault.StaticString(""),
			},
			"console_url": schema.StringAttribute{Computed: true, PlanModifiers: stable},
		},
	}
}

func (r *reservationResource) Configure(_ context.Context, req resource.ConfigureRequest, _ *resource.ConfigureResponse) {
	if c, ok := req.ProviderData.(*client); ok {
		r.client = c
	}
}

func (m *reservationModel) fill(r reservation) {
	m.ID = types.StringValue(r.ID)
	m.Board = types.StringValue(r.Board)
	m.Owner = types.StringValue(r.Owner)
	m.Purpose = types.StringValue(r.Purpose)
	m.ConsoleURL = types.StringValue(r.ConsoleURL)
}

func (r *reservationResource) Create(ctx context.Context, req resource.CreateRequest, resp *resource.CreateResponse) {
	var m reservationModel
	resp.Diagnostics.Append(req.Plan.Get(ctx, &m)...)
	if resp.Diagnostics.HasError() {
		return
	}
	in := reservation{Board: m.Board.ValueString(), Owner: m.Owner.ValueString(), Purpose: m.Purpose.ValueString()}
	var out reservation
	if err := r.client.do(ctx, http.MethodPost, "/v1/reservations", in, &out); err != nil {
		resp.Diagnostics.AddError("Cannot reserve board", err.Error())
		return
	}
	// Save the ID before polling. If polling fails, the object is tainted
	// instead of being orphaned on the controller.
	m.fill(out)
	resp.Diagnostics.Append(resp.State.Set(ctx, &m)...)
	tflog.Info(ctx, "reservation accepted", map[string]any{"id": out.ID, "board": out.Board})

	wait, cancel := context.WithTimeout(ctx, createTimeout)
	defer cancel()
	out, err := r.client.waitActive(wait, out.ID)
	if err != nil {
		resp.Diagnostics.AddError("Board did not become active", err.Error())
		return
	}
	m.fill(out)
	resp.Diagnostics.Append(resp.State.Set(ctx, &m)...)
}

func (r *reservationResource) Read(ctx context.Context, req resource.ReadRequest, resp *resource.ReadResponse) {
	var m reservationModel
	resp.Diagnostics.Append(req.State.Get(ctx, &m)...)
	if resp.Diagnostics.HasError() {
		return
	}
	out, err := r.client.get(ctx, m.ID.ValueString())
	if errors.Is(err, errNotFound) {
		resp.State.RemoveResource(ctx) // Deleted out of band: plan a create.
		return
	}
	if err != nil {
		resp.Diagnostics.AddError("Cannot read reservation", err.Error())
		return
	}
	m.fill(out)
	resp.Diagnostics.Append(resp.State.Set(ctx, &m)...)
}

func (r *reservationResource) Update(ctx context.Context, req resource.UpdateRequest, resp *resource.UpdateResponse) {
	var m reservationModel
	resp.Diagnostics.Append(req.Plan.Get(ctx, &m)...)
	if resp.Diagnostics.HasError() {
		return
	}
	in := reservation{Owner: m.Owner.ValueString(), Purpose: m.Purpose.ValueString()}
	var out reservation
	if err := r.client.do(ctx, http.MethodPatch, reservationPath(m.ID.ValueString()), in, &out); err != nil {
		resp.Diagnostics.AddError("Cannot update reservation", err.Error())
		return
	}
	m.fill(out)
	resp.Diagnostics.Append(resp.State.Set(ctx, &m)...)
}

func (r *reservationResource) Delete(ctx context.Context, req resource.DeleteRequest, resp *resource.DeleteResponse) {
	var m reservationModel
	resp.Diagnostics.Append(req.State.Get(ctx, &m)...)
	if resp.Diagnostics.HasError() {
		return
	}
	err := r.client.do(ctx, http.MethodDelete, reservationPath(m.ID.ValueString()), nil, nil)
	if err != nil && !errors.Is(err, errNotFound) {
		resp.Diagnostics.AddError("Cannot release board", err.Error())
	}
}

func (r *reservationResource) ImportState(ctx context.Context, req resource.ImportStateRequest, resp *resource.ImportStateResponse) {
	resource.ImportStatePassthroughID(ctx, path.Root("id"), req, resp)
}
