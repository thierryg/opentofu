# Overrides give computed attributes a fixed value during tests.
run "ids_are_exposed_by_board_name" {
  override_resource {
    target = terraform_data.board["a"]
    values = { id = "fixed-id-a" }
  }

  assert {
    condition     = output.ids["a"] == "fixed-id-a"
    error_message = "ids must be keyed by board name."
  }
  assert {
    condition     = output.ids["b"] != "fixed-id-a"
    error_message = "The override must reach only one instance."
  }
}
