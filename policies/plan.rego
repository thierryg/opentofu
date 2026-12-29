# Plan rules, evaluated on the output of "tofu show -json PLAN".
#   conftest test --policy policies --namespace plan --data waivers.json plan.json
package plan

import rego.v1

# Types whose loss is expensive. Deleting or replacing them needs a waiver.
protected_types := {"libvirt_volume", "libvirt_pool", "aws_db_instance", "aws_ebs_volume"}

# Addresses protected by naming convention, whatever their type.
protected_address(address) if regex.match(`(^|\.)(cache|database|artifacts)(\[|$)`, address)

changes contains rc if {
	some rc in input.resource_changes
	rc.mode == "managed"
}

is_protected(rc) if rc.type in protected_types

is_protected(rc) if protected_address(rc.address)

finding contains {"rule": "protected-destroy", "address": rc.address, "text": "would destroy a protected object"} if {
	some rc in changes
	"delete" in rc.change.actions
	is_protected(rc)
}

finding contains {"rule": "protected-forget", "address": rc.address, "text": "would drop a protected object from state"} if {
	some rc in changes
	"forget" in rc.change.actions
	is_protected(rc)
}

finding contains {"rule": "unencrypted-volume", "address": rc.address, "text": "volume is not encrypted"} if {
	some rc in changes
	rc.type == "aws_ebs_volume"
	writes(rc)
	not rc.change.after.encrypted
	not rc.change.after_unknown.encrypted
}

finding contains {"rule": "public-listener", "address": rc.address, "text": sprintf("port %v is open to the world", [rule.from_port])} if {
	some rc in changes
	rc.type == "aws_security_group"
	writes(rc)
	some rule in rc.change.after.ingress
	some cidr in rule.cidr_blocks
	cidr in {"0.0.0.0/0", "::/0"}
	rule.from_port != 443
}

writes(rc) if {
	some action in rc.change.actions
	action in {"create", "update"}
}

# A waiver names one rule and one address, and it expires.
waived(v) if {
	some w in data.waivers
	w.rule == v.rule
	w.address == v.address
	time.parse_rfc3339_ns(w.expires) > time.now_ns()
}

deny contains msg if {
	some v in finding
	not waived(v)
	msg := sprintf("[%s] %s %s", [v.rule, v.address, v.text])
}

warn contains msg if {
	some v in finding
	waived(v)
	msg := sprintf("[%s] %s waived", [v.rule, v.address])
}

# An unknown value is not a pass. Ask for a human decision.
warn contains msg if {
	some rc in changes
	rc.type == "aws_ebs_volume"
	rc.change.after_unknown.encrypted
	msg := sprintf("[unencrypted-volume] %s encryption is unknown until apply", [rc.address])
}
