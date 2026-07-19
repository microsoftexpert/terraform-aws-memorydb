###############################################################################
# tf_mod_aws_memorydb — composite MemoryDB for Redis/Valkey cluster
#
# Keystone: aws_memorydb_cluster.this. Plus a subnet group, an optional
# parameter group, optional RBAC users, and an optional named ACL binding those
# users to the cluster. TLS and at-rest encryption are mandatory on MemoryDB.
###############################################################################

locals {
 create_parameter_group = var.parameter_group != null
 effective_parameter_group = local.create_parameter_group ? aws_memorydb_parameter_group.this["this"].name: var.parameter_group_name

 create_acl = var.acl != null
 effective_acl_name = local.create_acl ? aws_memorydb_acl.this["this"].name: var.acl_name

 cluster_description = coalesce(var.description, "MemoryDB cluster ${var.name}")
}

###############################################################################
# Subnet group — places the cluster in caller-supplied (private) subnets
###############################################################################

resource "aws_memorydb_subnet_group" "this" {
 name = "${var.name}-subnets"
 description = var.subnet_group_description
 subnet_ids = var.subnet_ids

 tags = var.tags
}

###############################################################################
# Parameter group — created only when var.parameter_group is set
###############################################################################

resource "aws_memorydb_parameter_group" "this" {
 for_each = local.create_parameter_group ? { this = var.parameter_group }: {}

 name = "${var.name}-params"
 family = each.value.family
 description = each.value.description

 dynamic "parameter" {
 for_each = each.value.parameters
 content {
 name = parameter.key
 value = parameter.value
 }
 }

 tags = var.tags

 lifecycle {
 create_before_destroy = true
 }
}

###############################################################################
# RBAC users — members of the ACL
###############################################################################

resource "aws_memorydb_user" "this" {
 for_each = var.users

 user_name = each.value.user_name
 access_string = each.value.access_string

 authentication_mode {
 type = each.value.authentication_mode.type
 passwords = try(each.value.authentication_mode.passwords, null)
 }

 tags = merge(var.tags, try(each.value.tags, {}))
}

###############################################################################
# ACL — created only when var.acl is set; binds users to the cluster
###############################################################################

resource "aws_memorydb_acl" "this" {
 for_each = local.create_acl ? { this = var.acl }: {}

 name = coalesce(each.value.name, "${var.name}-acl")
 user_names = distinct(concat([for u in aws_memorydb_user.this: u.user_name],
 each.value.user_names))

 tags = merge(var.tags, try(each.value.tags, {}))

 lifecycle {
 create_before_destroy = true
 }
}

###############################################################################
# Keystone — MemoryDB cluster
###############################################################################

resource "aws_memorydb_cluster" "this" {
 name = var.name
 description = local.cluster_description

 acl_name = local.effective_acl_name
 node_type = var.node_type

 engine = var.engine
 engine_version = var.engine_version
 auto_minor_version_upgrade = var.auto_minor_version_upgrade

 # Topology
 num_shards = var.num_shards
 num_replicas_per_shard = var.num_replicas_per_shard
 data_tiering = var.data_tiering

 multi_region_cluster_name = var.multi_region_cluster_name

 # Placement / networking
 subnet_group_name = aws_memorydb_subnet_group.this.name
 security_group_ids = var.security_group_ids
 port = var.port
 ip_discovery = var.ip_discovery
 network_type = var.network_type

 parameter_group_name = local.effective_parameter_group

 # Encryption (secure baseline — TLS + at-rest always on)
 kms_key_arn = var.kms_key_arn
 tls_enabled = var.tls_enabled

 # Backups / snapshots
 snapshot_retention_limit = var.snapshot_retention_limit
 snapshot_window = var.snapshot_window
 snapshot_arns = var.snapshot_arns
 snapshot_name = var.snapshot_name
 final_snapshot_name = var.final_snapshot_name

 # Maintenance
 maintenance_window = var.maintenance_window
 sns_topic_arn = var.sns_topic_arn

 tags = var.tags

 dynamic "timeouts" {
 for_each = length(var.timeouts) > 0 ? [var.timeouts]: []
 content {
 create = try(timeouts.value.create, null)
 update = try(timeouts.value.update, null)
 delete = try(timeouts.value.delete, null)
 }
 }
}
