---
id: "B"
title: "Function reference"
---
Built-in functions of OpenTofu 1.13, grouped by use. Test any of them with `tofu console`.

## Strings

`chomp`, `endswith`, `format`, `formatlist`, `indent`, `join`, `lower`, `regex`, `regexall`, `replace`, `split`, `startswith`, `strcontains`, `strrev`, `substr`, `templatestring`, `title`, `trim`, `trimprefix`, `trimspace`, `trimsuffix`, `upper`

## Numbers

`abs`, `ceil`, `floor`, `log`, `max`, `min`, `parseint`, `pow`, `signum`, `sum`

## Collections

`alltrue`, `anytrue`, `chunklist`, `coalesce`, `coalescelist`, `compact`, `concat`, `contains`, `distinct`, `element`, `flatten`, `index`, `keys`, `length`, `lookup`, `matchkeys`, `merge`, `one`, `range`, `reverse`, `setintersection`, `setproduct`, `setsubtract`, `setunion`, `slice`, `sort`, `transpose`, `values`, `zipmap`

## Encoding

`base64decode`, `base64encode`, `base64gunzip`, `base64gzip`, `csvdecode`, `jsondecode`, `jsonencode`, `textdecodebase64`, `textencodebase64`, `urldecode`, `urlencode`, `yamldecode`, `yamlencode`

## Files

`abspath`, `basename`, `dirname`, `file`, `filebase64`, `fileexists`, `fileset`, `pathexpand`, `templatefile`

## Hashes, identifiers, and cryptography

`base64sha256`, `base64sha512`, `bcrypt`, `filebase64sha256`, `filebase64sha512`, `filemd5`, `filesha1`, `filesha256`, `filesha512`, `md5`, `rsadecrypt`, `sha1`, `sha256`, `sha512`, `uuid`, `uuidv5`

## Network

`cidrcontains`, `cidrhost`, `cidrnetmask`, `cidrsubnet`, `cidrsubnets`

## Date and time

`formatdate`, `plantimestamp`, `timeadd`, `timecmp`, `timestamp`

## Types, marks, and errors

`can`, `convert`, `ephemeralasnull`, `issensitive`, `nonsensitive`, `sensitive`, `tobool`, `tolist`, `tomap`, `tonumber`, `toset`, `tostring`, `try`, `type` (console only), `assumenotnull`, `assumeequal`, `assumestringprefix`, and the other members of the `assume...` family

## Examples

```hcl
locals {
  subnets  = cidrsubnets("10.77.0.0/22", 2, 2, 4)
  hostname = trimsuffix("builder.lab.internal.", ".")
  pairs    = setproduct(["arm64", "riscv64"], ["debug", "release"])
  merged   = merge({ owner = "ci" }, { purpose = "test" })
  port     = try(tonumber(regex(":([0-9]+)$", "tcp://hil:4001")[0]), 22)
}
```

`timestamp()` and `uuid()` return a new value on each run, so a resource that uses them changes on each plan. Use `plantimestamp()` for a value that stays fixed during one run.
