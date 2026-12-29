# Controls applied in Lab 18

1. `policies/source.rego` rejects `external` data sources before planning.
2. The plan job runs without network access and without long-lived secrets.

Run `../verify.sh` to see the leak and both controls.
