package plan_test

import data.plan
import rego.v1

change(type, name, actions, after, unknown) := {"resource_changes": [{
	"address": sprintf("%s.%s", [type, name]), "mode": "managed", "type": type, "name": name,
	"change": {"actions": actions, "after": after, "after_unknown": unknown},
}]}

test_blocks_replacing_a_volume if {
	count(plan.deny) == 1 with input as change("libvirt_volume", "root", ["delete", "create"], {}, {})
}

test_blocks_cache_by_name if {
	count(plan.deny) == 1 with input as change("terraform_data", "cache", ["delete"], null, {})
}

test_blocks_forgetting_a_volume if {
	count(plan.deny) == 1 with input as change("libvirt_volume", "root", ["forget"], null, {})
}

test_allows_ordinary_delete if {
	count(plan.deny) == 0 with input as change("terraform_data", "scratch", ["delete"], null, {})
}

test_valid_waiver_becomes_a_warning if {
	w := [{"rule": "protected-destroy", "address": "libvirt_volume.root", "expires": "2200-01-01T00:00:00Z"}]
	doc := change("libvirt_volume", "root", ["delete"], null, {})
	count(plan.deny) == 0 with input as doc with data.waivers as w
	count(plan.warn) == 1 with input as doc with data.waivers as w
}

test_expired_waiver_is_ignored if {
	w := [{"rule": "protected-destroy", "address": "libvirt_volume.root", "expires": "2020-01-01T00:00:00Z"}]
	count(plan.deny) == 1 with input as change("libvirt_volume", "root", ["delete"], null, {}) with data.waivers as w
}

test_blocks_unencrypted_volume if {
	count(plan.deny) == 1 with input as change("aws_ebs_volume", "d", ["create"], {"encrypted": false}, {})
}

test_unknown_encryption_warns if {
	doc := change("aws_ebs_volume", "d", ["create"], {}, {"encrypted": true})
	count(plan.deny) == 0 with input as doc
	count(plan.warn) == 1 with input as doc
}

listener(port) := change("aws_security_group", "s", ["create"], {"ingress": [{"from_port": port, "cidr_blocks": ["0.0.0.0/0"]}]}, {})

test_blocks_public_ssh_but_not_https if {
	count(plan.deny) == 1 with input as listener(22)
	count(plan.deny) == 0 with input as listener(443)
}
