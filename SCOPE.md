# SCOPE — terraform-azurerm-servicebus-namespace-disaster-recovery-config

## Design intent
Pairs two Service Bus namespaces for geo-disaster recovery and creates an **alias** — a stable DNS name that points at whichever namespace is currently primary. The single resource `azurerm_servicebus_namespace_disaster_recovery_config` is named `this`. That indirection is the entire value: clients connect to the alias, so a failover does not require them to be reconfigured. The module is organized around two things the pairing is commonly mistaken for and is not — **it is not a backup** (geo-DR replicates the messaging *topology*, not the messages sitting in it) and **it is not automatic** (a failover is an explicit operation performed outside Terraform, after which this configuration's view of which namespace is primary is stale).

## In scope
- `azurerm_servicebus_namespace_disaster_recovery_config` — a single resource named `this`, with its optional `timeouts` block.

## Out of scope / consumed by id
- Both Service Bus namespaces (`primary_namespace_id`, `partner_namespace_id`) — owned by `terraform-azurerm-servicebus-namespace`, consumed **by Resource ID**. The secondary must be in a different region, on the **Premium** SKU, and **empty** of queues and topics when the pairing is created.
- The authorization rule backing the alias (`alias_authorization_rule_id`) — owned by `terraform-azurerm-servicebus-namespace-authorization-rule`, consumed by Resource ID.
- **The failover itself.** Promoting the secondary is an explicit operation via the portal, CLI, or API — not a Terraform action, and not something this module can express.
- **Message replication.** Geo-DR replicates queues, topics and subscriptions; messages in them are not replicated and messages in flight at failover are lost.
- Queues, topics and subscriptions — owned by `terraform-azurerm-servicebus-namespace` as `for_each` children. Note they must exist on the *primary* only; the secondary is populated by the service.

## Consumes
| Input | Type | Source module |
|---|---|---|
| `primary_namespace_id` | `string` | `terraform-azurerm-servicebus-namespace` (`id`) |
| `partner_namespace_id` | `string` | `terraform-azurerm-servicebus-namespace` (`id`, a second instance in another region) |
| `alias_authorization_rule_id` | `string` | `terraform-azurerm-servicebus-namespace-authorization-rule` (`id`) |

## 🔑 Required Azure RBAC Roles / Permissions
- `Contributor` on **both** namespaces' resource groups, or a custom role covering `Microsoft.ServiceBus/namespaces/disasterRecoveryConfigs/*` on each.
- `Microsoft.ServiceBus/namespaces/authorizationRules/listKeys/action` to read the alias connection strings and default keys this module emits.

> Note the operational consequence: whoever can apply this configuration can **break the pairing and destroy the alias**, which removes the endpoint every client is connected to. Scope the role accordingly.

## Azure Prerequisites
- Two Service Bus namespaces on the **Premium** SKU, in different regions.
- The secondary namespace **empty** of queues and topics — the service refuses to pair a populated secondary.
- A globally unique alias name; it becomes `<name>.servicebus.windows.net`.
- Ideally a least-privilege authorization rule for the alias. Without one the alias connection strings fall back to `RootManageSharedAccessKey`.
- The caller configures the `provider "azurerm" { features {} }` block, auth, and subscription; the module declares none of these.

## Emits
| Output | Description | Kind |
|---|---|---|
| `id` | The Azure Resource ID of the disaster-recovery config | Passthrough |
| `name` | The config name, which is also the alias DNS name clients connect to | Passthrough |
| `primary_namespace_id` | The namespace this configuration was created with as primary | Passthrough |
| `partner_namespace_id` | The secondary namespace | Passthrough |
| `alias_authorization_rule_id` | The authorization rule backing the alias connection strings, or null | Passthrough |
| `uses_root_manage_key` | Whether the alias connection strings fall back to RootManageSharedAccessKey | Derived |
| `primary_connection_string_alias` | Primary connection string via the alias | Passthrough |
| `secondary_connection_string_alias` | Secondary connection string via the alias | Passthrough |
| `default_primary_key` | Primary key of the namespace's RootManageSharedAccessKey rule | Passthrough |
| `default_secondary_key` | Secondary key of the namespace's RootManageSharedAccessKey rule | Passthrough |
| `pairing_is_broken` | True when partner_namespace_id is an empty string - a configuration with no secondary, which the provider explicitly permits | Derived |
| `changing_the_partner_breaks_replication` | Constant true, and the sharpest edge on this resource | Constant |
| `destroy_breaks_the_pairing_first` | Constant true | Constant |
| `alias_name_is_client_facing_and_immutable` | Constant true | Constant |
| `uses_over_privileged_default_credential` | True when alias_authorization_rule_id is left null, in which case the alias connection strings carry the namespace's built-in RootManageSharedAccessKey - a credential that can delete every queue and topic in the namespace | Derived |
| `requires_premium_on_both_namespaces` | Constant true | Constant |
| `partner_must_be_empty_of_entities` | Constant true | Constant |
| `regions_are_not_checked_here` | Constant true | Constant |
| `failover_makes_this_configuration_stale` | Constant true, and the reason a failover needs a Terraform follow-up | Constant |
| `emits_the_namespace_root_keys` | Constant true, and it belongs in the permissions conversation | Constant |

> Four outputs are credentials and all are marked `sensitive = true`. Two of them are the namespace's **root manage** keys, which the provider computes on this resource — the most privileged credential the namespace has.

## Provider gotchas
- **`name` is the alias DNS name**, force-new and globally unique. Changing it means a new alias and a reconfiguration of every client.
- `primary_namespace_id` is force-new; **`partner_namespace_id` is not** — that is the re-pairing path.
- **After a failover, Terraform's view is stale.** The service swaps the roles, so the configured "primary" is now the standby. Terraform will try to restore the original arrangement on the next apply. Recovery is a state operation — remove and re-import with the namespaces the right way round — not a configuration edit.
- **Geo-DR is not a backup.** It replicates the topology, not the messages; in-flight messages are lost at failover.
- **A failover is manual.** Nothing in this resource triggers or detects one.
- Both namespaces must be **Premium**, in different regions, and the secondary must be **empty** at pairing time.
- `alias_authorization_rule_id` left null means the alias connection strings carry **`RootManageSharedAccessKey`** — a credential that can delete every entity in the namespace.
- A client using a namespace-specific connection string rather than the alias does **not** survive a failover.
- Deleting the resource **breaks the pairing and destroys the alias** — a client-visible event.
- This resource type does not support `tags`.
- The provider will not initialize without a caller-side `features {}` block; that belongs to the root module, not here.

## Design decisions
- Per this module suite's single-primary-resource convention, the resource is named `this`.
- **The documentation leads with what the pairing is not.** "Disaster recovery config" reads like a backup, and the two most consequential misunderstandings — that messages are replicated, and that failover is automatic — both follow from that reading. Correcting them is more valuable than enumerating fields.
- **`uses_root_manage_key` is emitted as a derived output** because the fallback is silent: leaving `alias_authorization_rule_id` null produces working alias connection strings that happen to carry the namespace's root manage key. A boolean in state makes that visible to a review, which a null field does not. This follows the same reasoning as emitting `content_supplied_inline` on the assembly module and `export_rules_granting_root_access` on the NetApp volume.
- **`alias_authorization_rule_id` is not defaulted** — there is nothing safe to default it to, since any rule this module invented would itself need permissions decided. The documentation asks for one instead and explains what null costs.
- The **post-failover staleness is documented as a state problem, not a configuration one**, because that is the shape of the fix: re-importing, not editing. Presenting it as an editable field would mislead.
- `name` is documented as an **externally-visible DNS name** rather than an internal label, because it ends up in client configuration everywhere and is force-new.
- The `default_primary_key` / `default_secondary_key` outputs are emitted because the provider computes them, and marked sensitive with an explicit note that they are the root manage keys — this suite would rather name a credential accurately than emit it quietly.
- This resource type does not support `tags`, so the universal tail carries `timeouts` only.
- These are this module suite's conventions; all argument facts are confirmed against the live provider schema.
