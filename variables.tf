###############################################################################
# Identity
###############################################################################

variable "name" {
 description = <<EOT
Name of the MemoryDB cluster. Also used as the base name for the subnet group
(`<name>-subnets`), the module-created parameter group (`<name>-params`), and the
module-created ACL (`<name>-acl`).

FORCE-NEW — changing this destroys and recreates the cluster (and all its data).
Must be 1-40 chars, begin with a lowercase letter, contain only lowercase
letters, digits, and hyphens, and not end with or contain consecutive hyphens.
EOT
 type = string

 validation {
 condition = can(regex("^[a-z][a-z0-9-]{0,39}$", var.name)) && !can(regex("--|-$", var.name))
 error_message = "name must be 1-40 chars, start with a lowercase letter, use only lowercase letters/digits/hyphens, and not end with or contain consecutive hyphens."
 }
}

###############################################################################
# Compute (required)
###############################################################################

variable "node_type" {
 description = <<EOT
Compute and memory capacity of the nodes in the cluster (e.g. `db.t4g.small`,
`db.r7g.large`). Required. See the MemoryDB supported-node-types documentation;
note MemoryDB uses the `db.*` family, not the ElastiCache `cache.*` family.
EOT
 type = string
}

###############################################################################
# Access control (ACL) — secure by default: named ACL, not open-access
###############################################################################

variable "acl" {
 description = <<EOT
When set, the module creates a dedicated `aws_memorydb_acl` bound to the cluster.
Its membership is every RBAC user created from `var.users` (by user_name) plus any
externally-managed names in `user_names`. This is the secure-by-default path —
prefer it over the built-in `open-access` ACL.

- name: ACL name. Null defaults to `<var.name>-acl`. FORCE-NEW.
- user_names: Additional, externally-managed MemoryDB user names to include
 alongside the users this module creates.
- tags: Per-ACL tags, merged over module tags.

Provide exactly one of `acl` or `acl_name`.
EOT
 type = object({
 name = optional(string)
 user_names = optional(list(string), [])
 tags = optional(map(string), {})
 })
 default = null
}

variable "acl_name" {
 description = <<EOT
Name of an existing, externally-managed Access Control List to associate with the
cluster. Used only when `acl` is null. Setting this to `open-access` disables RBAC
(strongly discouraged for PII/privacy-regulation workloads). Provide exactly one of `acl` or
`acl_name`.
EOT
 type = string
 default = null
}

###############################################################################
# RBAC users (members of the ACL)
###############################################################################

variable "users" {
 description = <<EOT
Map of MemoryDB RBAC users keyed by `user_id` (the resource name). Each becomes an
`aws_memorydb_user` and, when `var.acl` is set, is added to the module-created ACL.
Prefer sourcing passwords from `tf_mod_aws_secrets_manager` over inlining them.

- user_name: Username (max 40 chars). Required. FORCE-NEW.
- access_string: Redis ACL access string, e.g. `on ~* &* +@all`. Required.
- authentication_mode: Required block:
 - type: `password` or `iam`.
 - passwords: Set of up to two passwords (required/used when type = password).
- tags: Per-user tags, merged over module tags.

NOTE: all user attributes (including passwords) are stored in state as plaintext.
EOT
 type = map(object({
 user_name = string
 access_string = string
 authentication_mode = object({
 type = string
 passwords = optional(list(string))
 })
 tags = optional(map(string), {})
 }))
 default = {}

 # NOTE: not marked `sensitive` so user_id keys can drive for_each. The provider
 # stores passwords in state; prefer sourcing them from tf_mod_aws_secrets_manager.

 validation {
 condition = alltrue([for u in var.users: contains(["password", "iam"], u.authentication_mode.type)])
 error_message = "users[*].authentication_mode.type must be one of: password, iam."
 }
}

###############################################################################
# Networking (placement)
###############################################################################

variable "subnet_ids" {
 description = <<EOT
List of VPC subnet IDs for the subnet group this module creates. Place the cluster
in private subnets only (PII/privacy-regulation baseline — MemoryDB has no public endpoint). A
multi-shard / multi-replica cluster requires subnets spanning 2+ Availability
Zones. Wire from `tf_mod_aws_vpc`.
EOT
 type = list(string)

 validation {
 condition = length(var.subnet_ids) > 0
 error_message = "subnet_ids must contain at least one subnet."
 }
}

variable "subnet_group_description" {
 description = "Description for the subnet group created by this module."
 type = string
 default = "Managed by Terraform"
}

variable "security_group_ids" {
 description = <<EOT
Set of VPC security group IDs associated with the cluster. Restrict ingress to the
cluster port (6379 by default) to application security groups only; never expose
0.0.0.0/0. Wire from `tf_mod_aws_security_group`.
EOT
 type = list(string)
 default = []
}

variable "port" {
 description = "Port the cluster nodes accept connections on. FORCE-NEW. Null uses the engine default (6379)."
 type = number
 default = null
}

variable "ip_discovery" {
 description = "Mechanism the cluster uses to discover IP addresses. One of: ipv4, ipv6. To use ipv6, `network_type` must be ipv6 or dual_stack. Null uses the AWS default (ipv4)."
 type = string
 default = null

 validation {
 condition = var.ip_discovery == null || contains(["ipv4", "ipv6"], coalesce(var.ip_discovery, "ipv4"))
 error_message = "ip_discovery must be one of: ipv4, ipv6."
 }
}

variable "network_type" {
 description = "IP address type for the cluster. One of: ipv4, ipv6, dual_stack. FORCE-NEW. Null uses the AWS default (ipv4)."
 type = string
 default = null

 validation {
 condition = var.network_type == null || contains(["ipv4", "ipv6", "dual_stack"], coalesce(var.network_type, "ipv4"))
 error_message = "network_type must be one of: ipv4, ipv6, dual_stack."
 }
}

###############################################################################
# Engine & version
###############################################################################

variable "engine" {
 description = "Engine that runs on the cluster nodes. One of: redis, valkey. Null uses the AWS default (redis)."
 type = string
 default = null

 validation {
 condition = var.engine == null || contains(["redis", "valkey"], coalesce(var.engine, "redis"))
 error_message = "engine must be one of: redis, valkey."
 }
}

variable "engine_version" {
 description = "Version number of the engine. Downgrades are not supported. Null uses the latest available at creation; the running patch version is exposed as `engine_patch_version`."
 type = string
 default = null
}

variable "auto_minor_version_upgrade" {
 description = "Whether the cluster automatically receives minor engine version upgrades after launch. Defaults to true. FORCE-NEW."
 type = bool
 default = true
}

variable "maintenance_window" {
 description = "Weekly maintenance window in `ddd:hh24:mi-ddd:hh24:mi` UTC format (minimum 60 minutes), e.g. `sun:05:00-sun:09:00`. Null lets AWS choose."
 type = string
 default = null
}

variable "sns_topic_arn" {
 description = "ARN of an SNS topic to which cluster notifications are sent. Null disables notifications. Wire from an app-integration module."
 type = string
 default = null
}

###############################################################################
# Topology
###############################################################################

variable "num_shards" {
 description = "Number of shards in the cluster. Defaults to 1. More than one enables data sharding across the subnet group's AZs."
 type = number
 default = 1

 validation {
 condition = var.num_shards >= 1
 error_message = "num_shards must be at least 1."
 }
}

variable "num_replicas_per_shard" {
 description = <<EOT
Number of replicas applied to each shard (0-5). Defaults to 1 (resilience
baseline — at least one replica per shard, placed in a different AZ, for automatic
failover). Set 0 only with a documented exception.
EOT
 type = number
 default = 1

 validation {
 condition = var.num_replicas_per_shard >= 0 && var.num_replicas_per_shard <= 5
 error_message = "num_replicas_per_shard must be between 0 and 5."
 }
}

variable "data_tiering" {
 description = "Enables data tiering. FORCE-NEW. Only supported on r6gd node types. Defaults to false."
 type = bool
 default = false
}

variable "multi_region_cluster_name" {
 description = "Name of the multi-region cluster (from `aws_memorydb_multi_region_cluster`) this cluster is a member of. Null = standalone cluster."
 type = string
 default = null
}

###############################################################################
# Parameter group
###############################################################################

variable "parameter_group_name" {
 description = <<EOT
Name of an existing parameter group to associate with the cluster. Used only when
`parameter_group` is null. If both are null, the engine default parameter group is
used.
EOT
 type = string
 default = null
}

variable "parameter_group" {
 description = <<EOT
When set, the module creates a dedicated `aws_memorydb_parameter_group` and
associates it with the cluster (takes precedence over `parameter_group_name`).

- family: Engine version family the group applies to (e.g. `memorydb_redis7`,
 `memorydb_valkey7`). Required. FORCE-NEW.
- description: Optional description. FORCE-NEW.
- parameters: Map of parameter name => value (e.g. { maxmemory-policy = "allkeys-lru" }).

The created group's name is `<var.name>-params`.
EOT
 type = object({
 family = string
 description = optional(string, "Managed by Terraform")
 parameters = optional(map(string), {})
 })
 default = null
}

###############################################################################
# Encryption (secure by default)
###############################################################################

variable "kms_key_arn" {
 description = <<EOT
ARN of a customer-managed KMS key (CMK) used to encrypt the cluster at rest. Null
uses the AWS-managed key (MemoryDB is always encrypted at rest). FORCE-NEW. Wire
from `tf_mod_aws_kms` (arn output) for an auditable, revocable CMK over PII data.
EOT
 type = string
 default = null
}

variable "tls_enabled" {
 description = <<EOT
Whether in-transit encryption (TLS) is enabled on the cluster. Defaults to true
(secure baseline, and the AWS default). FORCE-NEW. RBAC requires TLS; set false
only with a documented exception.
EOT
 type = bool
 default = true
}

###############################################################################
# Backups / snapshots (secure by default)
###############################################################################

variable "snapshot_retention_limit" {
 description = <<EOT
Number of days MemoryDB retains automatic snapshots before deleting them (0-35).
Defaults to 7 (recovery baseline). Set 0 to disable automatic backups
(discouraged).
EOT
 type = number
 default = 7

 validation {
 condition = var.snapshot_retention_limit >= 0 && var.snapshot_retention_limit <= 35
 error_message = "snapshot_retention_limit must be between 0 and 35 days."
 }
}

variable "snapshot_window" {
 description = "Daily UTC time range during which MemoryDB takes a daily snapshot of each shard (minimum 60 minutes), e.g. `05:00-09:00`. Null lets AWS choose."
 type = string
 default = null
}

variable "snapshot_arns" {
 description = "List of S3 ARNs of RDB snapshot files used to seed the new cluster. FORCE-NEW. Object names in the ARNs cannot contain commas."
 type = list(string)
 default = null
}

variable "snapshot_name" {
 description = "Name of an existing snapshot to restore data from into the new cluster. FORCE-NEW."
 type = string
 default = null
}

variable "final_snapshot_name" {
 description = "Name of a final snapshot created when the cluster is destroyed. Set this for safety on stateful clusters; null skips the final snapshot."
 type = string
 default = null
}

###############################################################################
# Description
###############################################################################

variable "description" {
 description = "Description for the cluster. Null falls back to a generated description."
 type = string
 default = null
}

###############################################################################
# Universal tail: tags, then timeouts
###############################################################################

variable "tags" {
 description = <<EOT
A map of tags to assign to all taggable resources created by this module.
These merge with provider-level default_tags; resource tags win on key conflict.
The computed tags_all output reflects the merged set.
EOT
 type = map(string)
 default = {}
}

variable "timeouts" {
 description = "Optional Terraform operation timeouts for the keystone cluster resource."
 type = object({
 create = optional(string)
 update = optional(string)
 delete = optional(string)
 })
 default = {}
}
