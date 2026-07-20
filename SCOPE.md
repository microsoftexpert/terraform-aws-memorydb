# terraform-aws-memorydb — SCOPE

Composite module for a secure-by-default Amazon MemoryDB for Redis cluster — a
durable, in-memory database. It owns the cluster, its subnet group, parameter
group, ACL, and RBAC users, so a single module call produces a TLS-required,
KMS-encrypted MemoryDB cluster aligned with the Casey's (NPI / GLBA / FCA) baseline.

- **Module type:** Composite
- **Primary resource (keystone):** `aws_memorydb_cluster.this`

## In-scope resources

The module manages **all** of the following (allow-list):

- `aws_memorydb_cluster` — keystone
- `aws_memorydb_subnet_group` — placement across caller-supplied subnets
- `aws_memorydb_parameter_group` — engine parameters
- `aws_memorydb_user` — ACL members (RBAC users with access strings)
- `aws_memorydb_acl` — ACL binding users to the cluster

## Out-of-scope resources (consumed by reference)

Referenced by `arn`/`id`, never created here:

- VPC subnets — `subnet_ids` (from `terraform-aws-vpc`)
- Security groups — `security_group_ids` (from `terraform-aws-security-group`)
- KMS CMK for at-rest encryption — `kms_key_arn` (from `terraform-aws-kms`)
- RBAC user passwords / auth — Secrets Manager (from `terraform-aws-secrets-manager`)
- SNS topic for notifications — `sns_topic_arn` (app integration module)

## Consumes

| Input | Type | Source module |
|---|---|---|
| `subnet_ids` | `list(string)` | `terraform-aws-vpc` |
| `security_group_ids` | `list(string)` | `terraform-aws-security-group` |
| `kms_key_arn` | `string` (KMS key ARN, optional) | `terraform-aws-kms` |
| user passwords | `string` (sensitive) | `terraform-aws-secrets-manager` |
| `sns_topic_arn` | `string` (SNS ARN, optional) | app integration module |

## Required IAM permissions

Least-privilege actions the Terraform identity needs:

| Action | Required for |
|---|---|
| `memorydb:CreateCluster`, `memorydb:DeleteCluster`, `memorydb:UpdateCluster`, `memorydb:DescribeClusters` | Cluster lifecycle |
| `memorydb:CreateSubnetGroup`, `memorydb:DeleteSubnetGroup`, `memorydb:UpdateSubnetGroup`, `memorydb:DescribeSubnetGroups` | Subnet group |
| `memorydb:CreateParameterGroup`, `memorydb:DeleteParameterGroup`, `memorydb:UpdateParameterGroup`, `memorydb:DescribeParameterGroups` | Parameter group |
| `memorydb:CreateUser`, `memorydb:DeleteUser`, `memorydb:UpdateUser`, `memorydb:DescribeUsers` | RBAC users |
| `memorydb:CreateACL`, `memorydb:DeleteACL`, `memorydb:UpdateACL`, `memorydb:DescribeACLs` | ACL |
| `memorydb:TagResource`, `memorydb:UntagResource`, `memorydb:ListTags` | Tagging |
| `memorydb:CreateSnapshot`, `memorydb:DescribeSnapshots` | Automatic / final snapshots |
| `iam:CreateServiceLinkedRole` | First-time `AWSServiceRoleForMemoryDB` creation |
| `kms:DescribeKey`, `kms:CreateGrant`, `kms:RetireGrant` | When `kms_key_arn` (CMK) supplied for at-rest encryption |
| `ec2:CreateNetworkInterface`, `ec2:DescribeSubnets`, `ec2:DescribeSecurityGroups`, `ec2:DescribeVpcs` | VPC placement / ENI provisioning (via the SLR; describe calls validate the subnet group) |

## AWS Prerequisites

- **Service-linked role:** `AWSServiceRoleForMemoryDB` is auto-created on first use to let the service manage resources in your VPC.
- **Subnet group:** subnets must span at least two AZs for a multi-shard / multi-replica cluster.
- **CMK (optional):** at-rest encryption supports a customer-managed key; its key policy must allow MemoryDB.
- **ACL required:** a cluster must reference an ACL; the default `open-access` ACL is discouraged — define RBAC users and a named ACL.
- **TLS:** in-transit encryption (TLS) is always on for MemoryDB and cannot be disabled.
- **Engine availability:** the `engine_version` and `node_type` must be offered in the Region.
- **Node family:** MemoryDB uses the `db.*` node family (e.g. `db.r7g.large`), **not** the ElastiCache `cache.*` family.
- **Quotas:** default soft limits on nodes/clusters per Region (raisable via Service Quotas). Hitting the per-account cluster limit raises `ClusterQuotaForCustomerExceededFault`.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Cluster name | references |
| `arn` | Cluster ARN — cross-resource reference type | IAM policies, monitoring |
| `name` | Cluster name | CLI / console / app config |
| `cluster_endpoint_address` | Cluster (configuration) endpoint host | application config |
| `cluster_endpoint_port` | Cluster port | application config |
| `shards` | Shard topology details | monitoring |
| `acl_name` | Bound ACL name | references |
| `tags_all` | All tags incl. provider `default_tags` | governance/audit |

> Any emitted user password output is marked **`sensitive = true`**; prefer
> sourcing from Secrets Manager and not emitting it.

## Provider gotchas

- **FORCE-NEW fields:** `name`, `subnet_group_name`, `engine_version` downgrades, and `kms_key_arn` changes recreate the cluster.
- **TLS always on:** unlike ElastiCache, MemoryDB has no in-transit-encryption toggle — TLS is mandatory.
- **ACL coupling:** the cluster's `acl_name` must reference an existing ACL; create users and the ACL before (or alongside) the cluster.
- **`tags` vs `tags_all`.** Resource tags win over provider `default_tags`; `default_tags` is the caller's concern.
- **`final_snapshot_name`** captures a snapshot at destroy; set it for safety.
- **`arn` is the cross-resource reference type.**

## Secure-by-default decisions

| Posture | Default | Opt-out |
|---|---|---|
| At-rest encryption | KMS-encrypted (AWS-managed; CMK via `kms_key_arn`) | n/a (always encrypted) |
| In-transit encryption (TLS) | always on | n/a (cannot disable) |
| Access control | named ACL with RBAC users (not `open-access`) | `open-access` ACL (strongly discouraged) |
| Public exposure | private subnets only | n/a |
| Snapshots | `snapshot_retention_limit > 0` + `final_snapshot_name` set | `0` (disables) |
| Multi-AZ | `num_replicas_per_shard >= 1` across AZs | single replica |

## Design decisions

- One composite owns the cluster, subnet group, parameter group, RBAC users, and
  ACL so callers get a complete, durable, secured MemoryDB instance from one call.
- RBAC users are an optional `map(object)` keyed by user name and bound into a
  named ACL; the insecure `open-access` ACL is never the default.
- MemoryDB's mandatory TLS and at-rest encryption mean fewer opt-outs than
  ElastiCache — the secure posture is largely enforced by the service.
- Secrets are referenced, never stored as plaintext variables where avoidable.
