# Pairs two Service Bus namespaces and creates a geo-DR ALIAS — a stable DNS name pointing at whichever namespace is
# currently primary, so a failover does not require clients to be reconfigured.
#
# This replicates the messaging TOPOLOGY, not the messages. It is not a backup, and a failover is an explicit
# operation performed outside Terraform — after which this configuration's view of which namespace is primary is stale.
# See variables.tf.
resource "azurerm_servicebus_namespace_disaster_recovery_config" "this" {
  # Also the alias DNS name clients connect to. Force-new, and globally unique.
  name = var.name

  # Force-new. The partner is updatable — that is the re-pairing path.
  primary_namespace_id = var.primary_namespace_id
  partner_namespace_id = var.partner_namespace_id

  # Left null, the alias connection strings carry RootManageSharedAccessKey — see the variable description.
  alias_authorization_rule_id = var.alias_authorization_rule_id

  dynamic "timeouts" {
    for_each = var.timeouts != null ? [var.timeouts] : []
    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      update = try(timeouts.value.update, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
