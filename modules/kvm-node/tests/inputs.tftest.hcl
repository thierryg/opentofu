# Contract tests. The provider is mocked: no hypervisor is contacted.
mock_provider "libvirt" {}

variables {
  name            = "builder"
  pool            = "lab"
  base_image_path = "/var/lib/libvirt/images/base.qcow2"
  ssh_public_key  = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILabOnlyExampleKeyDoNotUse lab"
  network = {
    name    = "lab"
    address = "10.77.0.10/24"
    mac     = "52:54:00:77:00:10"
  }
}

run "defaults" {
  command = plan

  assert {
    condition     = libvirt_domain.this.memory == 512 && libvirt_domain.this.vcpu == 1
    error_message = "Default size changed. That is a breaking change for callers."
  }
  assert {
    condition     = output.ssh_target == "deploy@10.77.0.10"
    error_message = "ssh_target must be user@address without the prefix length."
  }
}

run "data_volumes_follow_the_system_disks" {
  command = plan
  variables {
    data_volume_paths = ["/var/lib/libvirt/images/lab/cache.qcow2"]
  }

  assert {
    condition     = libvirt_domain.this.devices.disks[2].target.dev == "vdc"
    error_message = "The first data volume must appear as vdc."
  }
}

run "seed_disables_password_login" {
  command = plan

  assert {
    condition     = yamldecode(libvirt_cloudinit_disk.seed.user_data).ssh_pwauth == false
    error_message = "Password login must stay disabled."
  }
}

run "rejects_bad_name" {
  command = plan
  variables {
    name = "Bad_Name"
  }
  expect_failures = [var.name]
}

run "rejects_small_memory" {
  command = plan
  variables {
    size = { memory_mib = 128 }
  }
  expect_failures = [var.size]
}
