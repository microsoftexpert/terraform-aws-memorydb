###############################################################################
# Primary outputs — id + arn (cross-resource reference type) + tags_all
###############################################################################

output "id" {
 description = "ID of the MemoryDB cluster (same as its name)."
 value = aws_memorydb_cluster.this.id
}

output "arn" {
 description = "ARN of the MemoryDB cluster (cross-resource reference type). Format: `arn:aws:memorydb:<region>:<account>:cluster/<name>`."
 value = aws_memorydb_cluster.this.arn
}

output "name" {
 description = "Name of the MemoryDB cluster."
 value = aws_memorydb_cluster.this.name
}

output "engine" {
 description = "Engine running on the cluster nodes (redis or valkey)."
 value = aws_memorydb_cluster.this.engine
}

output "engine_patch_version" {
 description = "Patch version number of the engine used by the cluster."
 value = aws_memorydb_cluster.this.engine_patch_version
}

output "tags_all" {
 description = "All tags on the cluster, including those inherited from provider default_tags (resource tags win on key conflict)."
 value = aws_memorydb_cluster.this.tags_all
}

###############################################################################
# Connectivity
###############################################################################

output "cluster_endpoint_address" {
 description = "DNS hostname of the cluster configuration endpoint — the connection target for clients."
 value = try(aws_memorydb_cluster.this.cluster_endpoint[0].address, null)
}

output "cluster_endpoint_port" {
 description = "Port number the cluster configuration endpoint listens on."
 value = try(aws_memorydb_cluster.this.cluster_endpoint[0].port, null)
}

output "shards" {
 description = "Set of shards in the cluster (name, num_nodes, slots, and per-node endpoints) — useful for monitoring and topology inspection."
 value = aws_memorydb_cluster.this.shards
}

###############################################################################
# Access control
###############################################################################

output "acl_name" {
 description = "Name of the ACL bound to the cluster (module-created or externally supplied)."
 value = aws_memorydb_cluster.this.acl_name
}

output "acl_arn" {
 description = "ARN of the ACL created by this module (null when an existing ACL is referenced via acl_name)."
 value = try(aws_memorydb_acl.this["this"].arn, null)
}

output "user_arns" {
 description = "Map of RBAC user_id => ARN for users created by this module."
 value = { for k, v in aws_memorydb_user.this: k => v.arn }
}

###############################################################################
# Subnet group
###############################################################################

output "subnet_group_name" {
 description = "Name of the subnet group created by this module."
 value = aws_memorydb_subnet_group.this.name
}

output "subnet_group_arn" {
 description = "ARN of the subnet group created by this module."
 value = aws_memorydb_subnet_group.this.arn
}

###############################################################################
# Parameter group
###############################################################################

output "parameter_group_name" {
 description = "Name of the parameter group associated with the cluster (module-created, caller-supplied, or null for the engine default)."
 value = try(aws_memorydb_parameter_group.this["this"].name, var.parameter_group_name, null)
}

output "parameter_group_arn" {
 description = "ARN of the parameter group created by this module (null when none is created)."
 value = try(aws_memorydb_parameter_group.this["this"].arn, null)
}
