output "id" {
  description = "The Azure Resource ID of the disaster-recovery config."
  value       = azurerm_servicebus_namespace_disaster_recovery_config.this.id
}

# The alias name is what clients actually connect to (<name>.servicebus.windows.net), which makes it the most
# operationally important value here — and force-new, so it is fixed for the pairing's lifetime.
output "name" {
  description = "The config name, which is also the alias DNS name clients connect to. Force-new."
  value       = azurerm_servicebus_namespace_disaster_recovery_config.this.name
}

output "primary_namespace_id" {
  description = "The namespace this configuration was created with as primary. After a failover the service has swapped the roles, so this no longer describes reality until the config is re-imported."
  value       = azurerm_servicebus_namespace_disaster_recovery_config.this.primary_namespace_id
}

output "partner_namespace_id" {
  description = "The secondary namespace. Updatable — this is the re-pairing path."
  value       = azurerm_servicebus_namespace_disaster_recovery_config.this.partner_namespace_id
}

# Emitted so a review can see whether the alias is issuing scoped credentials or the root manage key. A null here means
# the alias connection strings below carry RootManageSharedAccessKey.
output "alias_authorization_rule_id" {
  description = "The authorization rule backing the alias connection strings, or null. Null means they carry RootManageSharedAccessKey — a credential that can delete every entity in the namespace."
  value       = azurerm_servicebus_namespace_disaster_recovery_config.this.alias_authorization_rule_id
}

output "uses_root_manage_key" {
  description = "Whether the alias connection strings fall back to RootManageSharedAccessKey. True is the value to fix: supply alias_authorization_rule_id with a least-privilege rule instead."
  value       = var.alias_authorization_rule_id == null
}

# --- Alias credentials — the point of the pairing, and all four are credentials -------------------------------------
#
# A client using an alias connection string survives a failover; one using a namespace-specific string does not.

output "primary_connection_string_alias" {
  description = "Primary connection string via the alias. A client using this survives a failover."
  value       = azurerm_servicebus_namespace_disaster_recovery_config.this.primary_connection_string_alias
  sensitive   = true
}

output "secondary_connection_string_alias" {
  description = "Secondary connection string via the alias."
  value       = azurerm_servicebus_namespace_disaster_recovery_config.this.secondary_connection_string_alias
  sensitive   = true
}

# These two are the keys of RootManageSharedAccessKey specifically — the provider documents them as such. They are
# emitted because the provider computes them, and marked sensitive because they are the most privileged credential the
# namespace has.
output "default_primary_key" {
  description = "Primary key of the namespace's RootManageSharedAccessKey rule. The most privileged credential the namespace has — prefer a scoped rule for clients."
  value       = azurerm_servicebus_namespace_disaster_recovery_config.this.default_primary_key
  sensitive   = true
}

output "default_secondary_key" {
  description = "Secondary key of the namespace's RootManageSharedAccessKey rule."
  value       = azurerm_servicebus_namespace_disaster_recovery_config.this.default_secondary_key
  sensitive   = true
}

# ---------------------------------------------------------------------------------------------------------------------
# Derived facts - consequential, invisible in state, inferable from nothing else in the plan.
# ---------------------------------------------------------------------------------------------------------------------

output "pairing_is_broken" {
  description = "True when partner_namespace_id is an empty string - a configuration with no secondary, which the provider explicitly permits. That is a real operational state (a pairing deliberately broken and left broken), not a typo, which is why it is reported rather than refused. It does mean the alias currently has nothing to fail over to."
  value       = var.partner_namespace_id == ""
}

output "changing_the_partner_breaks_replication" {
  description = "Constant true, and the sharpest edge on this resource. partner_namespace_id is the one updatable field, and the provider's update calls BreakPairing, WAITS for the break to complete, and only then re-pairs against the new partner. A one-line edit therefore reads as an ordinary in-place diff and is in fact a geo-replication outage window during which the alias has no standby. Nothing in the plan conveys that."
  value       = true
}

output "destroy_breaks_the_pairing_first" {
  description = "Constant true. Destroying this resource is not a metadata cleanup: the provider breaks the pairing, waits for the service to confirm it, then deletes the config and waits for it to vanish. Geo-disaster-recovery for the namespace genuinely ends at that point, and the alias DNS name is released."
  value       = true
}

output "alias_name_is_client_facing_and_immutable" {
  description = "Constant true. The name becomes <name>.servicebus.windows.net, which is the endpoint clients are configured with - and it is force-new, so correcting it means a new alias and a reconfiguration of every client. It must also be globally unique, like a namespace name, so a collision is discovered at apply."
  value       = true
}

output "uses_over_privileged_default_credential" {
  description = "True when alias_authorization_rule_id is left null, in which case the alias connection strings carry the namespace's built-in RootManageSharedAccessKey - a credential that can delete every queue and topic in the namespace. It is the default only because the service has to pick something. Supply a scoped namespace authorization rule instead."
  value       = var.alias_authorization_rule_id == null
}

output "requires_premium_on_both_namespaces" {
  description = "Constant true. Geo-disaster recovery is a Premium-tier feature and BOTH namespaces must be Premium; Standard and Basic cannot participate. This module takes both by ID and never reads their SKUs, so an ineligible namespace fails at apply rather than at plan."
  value       = true
}

output "partner_must_be_empty_of_entities" {
  description = "Constant true. The secondary namespace must contain no queues or topics when the pairing is created - the pairing replicates the primary's entities into it, and an existing entity blocks that. So the ordering matters: create the secondary, pair it, and only then let anything create entities on the primary."
  value       = true
}

output "regions_are_not_checked_here" {
  description = "Constant true. The two namespaces must be in different regions, and this module takes both by Resource ID and never reads their locations - so a same-region pairing passes every offline check and is refused by Azure at apply."
  value       = true
}

output "failover_makes_this_configuration_stale" {
  description = "Constant true, and the reason a failover needs a Terraform follow-up. The service swaps the roles on failover: what this configuration names as primary becomes the standby. Terraform's next plan will try to restore the original arrangement, which is not what anyone wants mid-incident. Recovering is a STATE operation - remove and re-import with the namespaces the right way round - not a configuration edit."
  value       = true
}

output "emits_the_namespace_root_keys" {
  description = "Constant true, and it belongs in the permissions conversation. This resource computes default_primary_key and default_secondary_key - the RootManageSharedAccessKey pair for the namespace - so Terraform reads the most privileged credential the namespace has on every refresh. Anyone able to run plan against this configuration can read those keys, and they land in state in plaintext regardless of the sensitive marking."
  value       = true
}
