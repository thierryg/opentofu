# Source rules. Run them BEFORE "tofu plan": planning already executes
# providers and external data sources, so a plan-time check comes too late.
#   conftest test --policy policies --namespace source --parser hcl2 *.tofu
package source

import rego.v1

blocked_data := {"external", "http"}

allowed_provider_prefixes := {
	"registry.opentofu.org/hashicorp/", "hashicorp/",
	"registry.opentofu.org/dmacvicar/libvirt", "dmacvicar/libvirt",
	"lab.internal/embedded/",
}

deny contains msg if {
	some kind in blocked_data
	some name, _ in input.data[kind]
	msg := sprintf("data.%s.%s runs or fetches untrusted content during plan", [kind, name])
}

deny contains msg if {
	some kind, instances in input.resource
	some name, bodies in instances
	walk(bodies, [path, _])
	path[count(path) - 1] == "provisioner"
	msg := sprintf("%s.%s uses a provisioner", [kind, name])
}

deny contains msg if {
	walk(input.terraform, [path, value])
	path[count(path) - 1] == "source"
	is_string(value)
	not allowed(value)
	msg := sprintf("provider source %s is not on the allowlist", [value])
}

allowed(source) if {
	some prefix in allowed_provider_prefixes
	startswith(source, prefix)
}
