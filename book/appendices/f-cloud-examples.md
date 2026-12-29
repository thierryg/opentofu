---
id: "F"
title: "Cloud examples"
---
Small configurations for nine platforms, stored in `labs/cloud/`. `labs/cloud/verify.sh` checks each one against the real provider schema with `tofu validate`. Nobody has applied them to a real account for this course, so review region names, sizes, and costs first.

Every example reads its credentials from the environment. None of them contains a key.

## AWS: a bucket for state

```hcl include=labs/cloud/aws/main.tofu
```

Use the bucket from another stack, with locking in S3 itself:

```hcl
terraform {
  backend "s3" {
    bucket       = "acme-tofu-state"
    key          = "network/terraform.tfstate"
    region       = "eu-west-3"
    encrypt      = true
    use_lockfile = true
  }
}
```

### Exercises

1. Move the state of the bucket stack into the bucket that it creates. Module 10 describes the bootstrap order.
2. Write a bucket policy that lets the plan role read and lock, but not write, the state object.
3. Create the same bucket with the AWS CLI, then adopt it with `import` blocks. The plan must contain no change.
4. Add client-side encryption with the `aws_kms` key provider. Which two permissions does the plan role need?

::: notes
Hints. For exercise 2, the plan role needs `s3:GetObject` on the state key, and `s3:PutObject` and `s3:DeleteObject` on the `.tflock` object only. For exercise 4, the role needs `kms:GenerateDataKey` and `kms:Decrypt`.
:::

## Google Cloud: a private VM

```hcl include=labs/cloud/gcp/main.tofu
```

## Azure: storage without shared keys

```hcl include=labs/cloud/azure/main.tofu
```

## OVHcloud: managed Kubernetes

```hcl include=labs/cloud/ovh/main.tofu
```

## Scaleway: an instance with a security group

```hcl include=labs/cloud/scaleway/main.tofu
```

## Hetzner Cloud: an ARM64 builder

```hcl include=labs/cloud/hetzner/main.tofu
```

## DigitalOcean: a droplet with a firewall

```hcl include=labs/cloud/digitalocean/main.tofu
```

## Cloudflare: a DNS record

```hcl include=labs/cloud/cloudflare/main.tofu
```

## OpenStack: an instance on a private network

```hcl include=labs/cloud/openstack/main.tofu
```

## Several clouds in one project

Give each cloud its own stack and state. A single state that spans two clouds fails when either API is down, and it needs credentials for both. Connect the stacks with a small contract, as Module 10 shows, and use one DNS stack in front of them.
