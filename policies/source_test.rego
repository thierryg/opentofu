package source_test

import data.source
import rego.v1

test_blocks_external_data if {
	count(source.deny) == 1 with input as {"data": {"external": {"x": [{"program": ["sh"]}]}}}
}

test_blocks_provisioner if {
	count(source.deny) == 1 with input as {"resource": {"terraform_data": {"x": [{"provisioner": {"local-exec": [{}]}}]}}}
}

test_blocks_unknown_provider if {
	doc := {"terraform": [{"required_providers": [{"x": {"source": "evil/random", "version": "1"}}]}]}
	count(source.deny) == 1 with input as doc
}

test_allows_known_provider if {
	doc := {"terraform": [{"required_providers": [{"x": {"source": "hashicorp/random"}}]}]}
	count(source.deny) == 0 with input as doc
}
