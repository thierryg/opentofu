package provider

import (
	"context"
	"net/http"

	"github.com/hashicorp/terraform-plugin-framework/datasource"
	"github.com/hashicorp/terraform-plugin-framework/datasource/schema"
	"github.com/hashicorp/terraform-plugin-framework/types"
)

type boardsDataSource struct{ client *client }

type boardsModel struct {
	Arch  types.String `tfsdk:"arch"`
	Names types.List   `tfsdk:"names"`
}

func newBoardsDataSource() datasource.DataSource { return &boardsDataSource{} }

func (d *boardsDataSource) Metadata(_ context.Context, req datasource.MetadataRequest, resp *datasource.MetadataResponse) {
	resp.TypeName = req.ProviderTypeName + "_boards"
}

func (d *boardsDataSource) Schema(_ context.Context, _ datasource.SchemaRequest, resp *datasource.SchemaResponse) {
	resp.Schema = schema.Schema{
		Description: "Lists boards known to the lab controller.",
		Attributes: map[string]schema.Attribute{
			"arch":  schema.StringAttribute{Optional: true, Description: "Keep only this architecture."},
			"names": schema.ListAttribute{Computed: true, ElementType: types.StringType, Description: "Board names."},
		},
	}
}

func (d *boardsDataSource) Configure(_ context.Context, req datasource.ConfigureRequest, _ *datasource.ConfigureResponse) {
	if c, ok := req.ProviderData.(*client); ok {
		d.client = c
	}
}

func (d *boardsDataSource) Read(ctx context.Context, req datasource.ReadRequest, resp *datasource.ReadResponse) {
	var m boardsModel
	resp.Diagnostics.Append(req.Config.Get(ctx, &m)...)
	if resp.Diagnostics.HasError() {
		return
	}
	if d.client == nil {
		resp.Diagnostics.AddError("Provider not configured", "The hil provider has no usable endpoint.")
		return
	}
	var all []board
	if err := d.client.do(ctx, http.MethodGet, "/v1/boards", nil, &all); err != nil {
		resp.Diagnostics.AddError("Cannot list boards", err.Error())
		return
	}
	names := []string{}
	for _, b := range all {
		if m.Arch.IsNull() || m.Arch.ValueString() == b.Arch {
			names = append(names, b.Name)
		}
	}
	list, diags := types.ListValueFrom(ctx, types.StringType, names)
	resp.Diagnostics.Append(diags...)
	m.Names = list
	resp.Diagnostics.Append(resp.State.Set(ctx, &m)...)
}
