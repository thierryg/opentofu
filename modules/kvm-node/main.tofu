locals {
  gib = 1024 * 1024 * 1024

  user_data = templatefile("${path.module}/templates/user-data.yaml.tftpl", {
    hostname       = var.name
    ssh_public_key = var.ssh_public_key
  })

  network_config = templatefile("${path.module}/templates/network-config.yaml.tftpl", {
    mac     = var.network.mac
    address = var.network.address
    gateway = var.network.gateway
  })

  data_disks = [
    for index, path in var.data_volume_paths : {
      driver = { name = "qemu", type = "qcow2" }
      source = { file = { file = path } }
      target = { dev = format("vd%s", substr("cdefghij", index, 1)), bus = "virtio" }
    }
  ]
}

resource "libvirt_volume" "root" {
  name     = "${var.name}-root.qcow2"
  pool     = var.pool
  capacity = var.size.disk_gib * local.gib
  target   = { format = { type = "qcow2" } }

  backing_store = {
    path   = var.base_image_path
    format = { type = "qcow2" }
  }
}

resource "libvirt_cloudinit_disk" "seed" {
  name           = "${var.name}-seed"
  user_data      = local.user_data
  network_config = local.network_config
  meta_data      = yamlencode({ instance-id = var.name, local-hostname = var.name })
}

resource "libvirt_volume" "seed" {
  name = "${var.name}-seed.iso"
  pool = var.pool

  create = {
    content = { url = libvirt_cloudinit_disk.seed.path }
  }
}

resource "libvirt_domain" "this" {
  name        = var.name
  type        = "kvm"
  vcpu        = var.size.vcpu
  memory      = var.size.memory_mib
  memory_unit = "MiB"
  running     = true

  cpu = { mode = "host-passthrough" }
  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    type_machine = "q35"
    boot_devices = [{ dev = "hd" }]
  }

  devices = {
    # Disks use file paths, not pool/volume pairs: on AppArmor hosts,
    # virt-aa-helper does not resolve volume disks and denies the backing file.
    disks = concat([
      {
        driver = { name = "qemu", type = "qcow2" }
        source = { file = { file = libvirt_volume.root.path } }
        target = { dev = "vda", bus = "virtio" }
      },
      {
        # Seed on virtio, not SATA: the Debian cloud kernel has no AHCI driver.
        driver = { name = "qemu", type = "raw" }
        source = { file = { file = libvirt_volume.seed.path } }
        target = { dev = "vdb", bus = "virtio" }
      },
    ], local.data_disks)

    interfaces = [{
      mac    = { address = var.network.mac }
      model  = { type = "virtio" }
      source = { network = { network = var.network.name } }
    }]

    # Debian cloud images log to ttyS0. Without a serial port, boot can stall.
    serials  = [{ target = { port = 0 } }]
    consoles = [{ target = { type = "serial", port = 0 } }]
  }

  lifecycle {
    replace_triggered_by = [libvirt_volume.root.id]
  }
}
