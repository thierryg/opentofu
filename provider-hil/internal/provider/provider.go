// Package provider implements the hil provider.
package provider

import (
	"context"
	"os"

	"github.com/hashicorp/terraform-plugin-framework/datasource"
	"github.com/hashicorp/terraform-plugin-framework/path"
	"github.com/hashicorp/terraform-plugin-framework/provider"
	"github.com/hashicorp/terraform-plugin-framework/provider/schema"
	"github.com/hashicorp/terraform-plugin-framework/resource"
	"github.com/hashicorp/terraform-plugin-framework/types"
)

type hilProvider struct{ version string }

type providerModel struct {
	Endpoint types.String `tfsdk:"endpoint"`
	Token    types.String `tfsdk:"token"`
}

// New returns the provider factory used by main and by the tests.
func New(version string) func() provider.Provider {
	return func() provider.Provider { return &hilProvider{version: version} }
}

func (p *hilProvider) Metadata(_ context.Context, _ provider.MetadataRequest, resp *provider.MetadataResponse) {
	resp.TypeName = "hil"
	resp.Version = p.version
}

func (p *hilProvider) Schema(_ context.Context, _ provider.SchemaRequest, resp *provider.SchemaResponse) {
	resp.Schema = schema.Schema{
		Description: "Manages board reservations in a hardware-in-the-loop lab.",
		Attributes: map[string]schema.Attribute{
			"endpoint": schema.StringAttribute{
				Optional:    true,
				Description: "Controller URL. Defaults to HIL_ENDPOINT.",
			},
			"token": schema.StringAttribute{
				Optional:    true,
				Sensitive:   true,
				Description: "API token. Defaults to HIL_TOKEN. Prefer the environment variable.",
			},
		},
	}
}

func (p *hilProvider) Configure(ctx context.Context, req provider.ConfigureRequest, resp *provider.ConfigureResponse) {
	var cfg providerModel
	resp.Diagnostics.Append(req.Config.Get(ctx, &cfg)...)
	if resp.Diagnostics.HasError() {
		return
	}
	// Unknown values are legal here, for example when the endpoint comes from
	// a resource that does not exist yet. Say so instead of failing later.
	if cfg.Endpoint.IsUnknown() || cfg.Token.IsUnknown() {
		resp.Diagnostics.AddWarning("HIL provider is not configured yet",
			"The endpoint or token is unknown until apply. Resources cannot be read during this plan.")
		return
	}
	endpoint, token := os.Getenv("HIL_ENDPOINT"), os.Getenv("HIL_TOKEN")
	if !cfg.Endpoint.IsNull() {
		endpoint = cfg.Endpoint.ValueString()
	}
	if !cfg.Token.IsNull() {
		token = cfg.Token.ValueString()
	}
	if endpoint == "" {
		resp.Diagnostics.AddAttributeError(path.Root("endpoint"), "Missing endpoint", "Set endpoint or HIL_ENDPOINT.")
	}
	if token == "" {
		resp.Diagnostics.AddAttributeError(path.Root("token"), "Missing token", "Set token or HIL_TOKEN.")
	}
	if resp.Diagnostics.HasError() {
		return
	}
	c := newClient(endpoint, token)
	resp.ResourceData = c
	resp.DataSourceData = c
}

func (p *hilProvider) Resources(context.Context) []func() resource.Resource {
	return []func() resource.Resource{newReservationResource}
}

func (p *hilProvider) DataSources(context.Context) []func() datasource.DataSource {
	return []func() datasource.DataSource{newBoardsDataSource}
}
