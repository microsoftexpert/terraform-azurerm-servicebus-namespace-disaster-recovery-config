# ---------------------------------------------------------------------------------------------------------------------
# Primary identity
#
# A geo-disaster-recovery config pairs two Service Bus namespaces and creates an ALIAS — a stable DNS name that points
# at whichever namespace is currently primary. Clients connect to the alias, so a failover does not require them to be
# reconfigured. That indirection is the entire value of the resource.
#
# Two things this pairing is NOT:
#   * It is not a backup. Geo-DR replicates the messaging TOPOLOGY (queues, topics, subscriptions) — it does not
#     replicate the MESSAGES sitting in them. Messages in flight at failover are lost.
#   * It is not automatic. A failover is an explicit operation, performed outside Terraform.
# ---------------------------------------------------------------------------------------------------------------------

variable "name" {
  description = <<-EOT
    The name of the disaster-recovery config — and, more importantly, **the alias DNS name that gets created**. Clients
    connect to `<name>.servicebus.windows.net`, so this string ends up in client configuration everywhere.

    Immutable: changing it forces a new resource, which means a new alias and a reconfiguration of every client.
    Treat it as a permanent, externally-visible name rather than an internal label — it must also be globally unique,
    like a namespace name.

    THE PROVIDER APPLIES NO VALIDATION TO THIS FIELD AT ALL - not a length check, not a character check,
    despite it becoming a public DNS label. The checks below mirror Service Bus namespace naming, which
    is what the alias has to satisfy.
  EOT
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9-]{4,48}[a-zA-Z0-9]$", var.name))
    error_message = "name must be 6-50 characters of letters, digits and hyphens, starting with a letter and ending with a letter or digit - the same rules a Service Bus namespace name follows, because this string becomes the alias DNS label <name>.servicebus.windows.net. The provider applies NO check here, so an unusable name would otherwise reach Azure."
  }

  validation {
    condition     = !can(regex("--", var.name))
    error_message = "name must not contain consecutive hyphens - it is a DNS label, and a doubled hyphen is rejected by the service rather than by the provider."
  }
}

variable "primary_namespace_id" {
  description = <<-EOT
    The Resource ID of the **primary** namespace — the one being replicated from. Wire this from
    `terraform-azurerm-servicebus-namespace`'s `id` output.

    Immutable: changing this forces a new resource. Note also that after a failover the roles have swapped in the
    service, so this field no longer describes reality — see the note on `partner_namespace_id`.

    The provider applies NO validation to this field - it is a Resource ID with no ID check at all, so a
    name or a partial path reaches Azure unexamined. The check below is anchored to the namespace type.
  EOT
  type        = string

  validation {
    condition = can(regex(
      "^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]ServiceBus/namespaces/[^/]+$",
      var.primary_namespace_id
    ))
    error_message = "primary_namespace_id must be a full Service Bus NAMESPACE Resource ID of the form /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.ServiceBus/namespaces/<name>. The pattern is anchored to that exact type. The provider applies no check to this field, so a namespace NAME rather than its ID would otherwise reach Azure."
  }
}

variable "partner_namespace_id" {
  description = <<-EOT
    The Resource ID of the **secondary** namespace — the one being replicated to. It must be in a different region from
    the primary, and it must be **empty** of queues and topics when the pairing is created.

    Unlike `name` and `primary_namespace_id`, this field is **updatable** — that is the re-pairing path, used to
    break a pairing and point the alias at a different secondary.

    **After a failover, Terraform's view is stale.** The service promotes the secondary to primary, so what this
    configuration calls the primary is now the standby and vice versa. Terraform will try to restore the original
    arrangement on the next apply. Recovering from that is a state operation — remove and re-import the config with the
    namespaces the right way round — not a configuration edit. Plan a failover as an event that requires a Terraform
    reconciliation afterwards.

    Both namespaces must be **Premium** SKU. Geo-DR is not available on Standard or Basic.

    **EDITING THIS FIELD BREAKS GEO-REPLICATION AND RE-ESTABLISHES IT.** The provider's update calls
    `BreakPairing`, waits for the break to complete, and only then re-pairs against the new partner. So a
    one-line change here reads as an ordinary in-place diff and is in fact a replication outage window -
    during which the alias has no standby. Nothing in the plan says so.

    The provider accepts an EMPTY STRING here (`ValidateResourceIDOrEmpty`), which expresses a config
    with no partner - a broken pairing left in place. That is legal and is reported by
    `pairing_is_broken` rather than refused, because it is a real operational state rather than a typo.
  EOT
  type        = string

  validation {
    condition = var.partner_namespace_id == "" || can(regex(
      "^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]ServiceBus/namespaces/[^/]+$",
      var.partner_namespace_id
    ))
    error_message = "partner_namespace_id must be a full Service Bus NAMESPACE Resource ID of the form /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.ServiceBus/namespaces/<name>, or an empty string to express a broken pairing. The pattern is anchored to that exact type, so a queue, topic or authorization-rule ID - all of which extend the same path - is rejected."
  }

  # Placed here, reading primary_namespace_id one-directionally: primary carries no check against
  # partner, so the reference is acyclic.
  validation {
    condition     = var.partner_namespace_id == "" || lower(var.partner_namespace_id) != lower(var.primary_namespace_id)
    error_message = "partner_namespace_id must differ from primary_namespace_id - a namespace cannot be its own geo-DR partner. The two must also be in DIFFERENT REGIONS, which this module cannot check because it takes both by ID and never reads their locations."
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Alias authorization
# ---------------------------------------------------------------------------------------------------------------------

variable "alias_authorization_rule_id" {
  description = <<-EOT
    The Resource ID of a namespace authorization rule whose keys the alias connection strings should use. Defaults to
    null, in which case the alias uses the namespace's built-in **`RootManageSharedAccessKey`**.

    **Supply one.** Leaving this null means the alias connection strings this module emits carry the root
    manage key — a credential that can delete every queue and topic in the namespace. That is a wildly
    over-privileged credential to hand a messaging client, and it is the default only because the service has to pick
    something.

    Wire this from `terraform-azurerm-servicebus-namespace-authorization-rule`'s `id` output, scoped to just the
    permissions the clients need.

    The provider checks only that this is non-empty - not that it is a Resource ID, and not that the rule
    belongs to either namespace in the pairing. The check below anchors the shape; whether the rule is on
    the right namespace is something only an apply will discover.
  EOT
  type        = string
  default     = null

  validation {
    condition = var.alias_authorization_rule_id == null || can(regex(
      "^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]ServiceBus/namespaces/[^/]+/authorizationRules/[^/]+$",
      var.alias_authorization_rule_id
    ))
    error_message = "alias_authorization_rule_id must be a full NAMESPACE authorization-rule Resource ID of the form /subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.ServiceBus/namespaces/<ns>/authorizationRules/<rule>. A QUEUE or TOPIC authorization rule extends a different path and is rejected - the alias takes a namespace-level rule."
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# Universal tail — this resource type does not support tags, so only timeouts is carried
# ---------------------------------------------------------------------------------------------------------------------

variable "timeouts" {
  description = <<-EOT
    Optional operation triggers timeouts (Go duration strings, e.g. "30m").
      create = defaults to 30m
      read   = defaults to 5m
      update = defaults to 30m
      delete = defaults to 30m

    Pairing and breaking a pairing are both slow relative to most Service Bus operations, because the service
    replicates the topology. Raise `create` and `delete` for a namespace with many entities.

    Deleting this resource **breaks the pairing and destroys the alias**, so every client connected via the alias
    loses its endpoint. That is a client-visible event, not a quiet cleanup.
  EOT
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
}
