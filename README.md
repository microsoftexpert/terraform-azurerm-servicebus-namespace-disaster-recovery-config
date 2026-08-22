# ☁️ Azure **Service Bus Namespace Disaster Recovery Config** Terraform Module

> Pairs two Service Bus namespaces and creates the geo-DR **alias** (`azurerm_servicebus_namespace_disaster_recovery_config`) — a stable DNS name clients keep using across a failover. Targets `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12.0-7B42BC?logo=terraform)](https://developer.hashicorp.com/terraform)
[![Provider](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?logo=microsoftazure)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-disaster-recovery-config)
[![Type](https://img.shields.io/badge/type-standalone-8957E5)](https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-disaster-recovery-config)
[![Resources](https://img.shields.io/badge/1%20resource%20%2F%201%20block-2E7D32)](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/servicebus_namespace_disaster_recovery_config)

## 🧩 Overview

- 🔗 Declares one geo-disaster-recovery pairing between two Service Bus namespaces, as a keystone resource named `this`.
- 🏷️ Creates an **alias** — a stable DNS name pointing at whichever namespace is currently primary. Clients connect to the alias, so a failover requires no client reconfiguration. That indirection is the entire value of the resource.
- ⚠️ **Not a backup.** Geo-DR replicates the messaging *topology* — queues, topics, subscriptions — not the *messages* in them. Messages in flight at failover are lost.
- ⚠️ **Not automatic.** A failover is an explicit operation performed outside Terraform, after which this configuration's view of which namespace is primary is stale.
- 🔒 Emits `uses_root_manage_key` as a derived boolean, so a review can see at a glance whether the alias connection strings carry a least-privilege rule or the namespace's root manage key.
- 🧾 Documents the four sensitive outputs for what they are: two alias connection strings and the two `RootManageSharedAccessKey` keys.

> 💡 **Why it matters:** The two things this resource is *not* cause most of the disappointment. Teams enable geo-DR, assume messages are replicated, and discover at failover that the queues exist and are empty. And teams assume the failover is automatic, then wait for one that never happens. The pairing buys exactly one thing: a client-visible endpoint that survives a region loss, and a topology waiting on the other side. Design around that, and it is genuinely valuable.

## ❤️ Support this project

If this module saves you time, please consider supporting its continued development:

- ⭐ **Star** the repository on GitHub.
- 🤝 Connect on **LinkedIn**: [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee**: [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

```mermaid
flowchart LR
  rg["terraform-azurerm-resource-group"]
  kv["terraform-azurerm-key-vault"]
  ra["terraform-azurerm-role-assignments: the Entra ID alternative to SAS"]
  ns["terraform-azurerm-servicebus-namespace: composite, owns queues topics subscriptions rules"]
  nsar["terraform-azurerm-servicebus-namespace-authorization-rule: WHOLE namespace"]
  qar["terraform-azurerm-servicebus-queue-authorization-rule: one queue"]
  tar["terraform-azurerm-servicebus-topic-authorization-rule: one topic"]
  cmk["terraform-azurerm-servicebus-namespace-customer-managed-key: system-assigned identity path"]
  dr["terraform-azurerm-servicebus-namespace-disaster-recovery-config: creates the ALIAS"]
  pe["terraform-azurerm-private-endpoint: private connectivity to the namespace"]
  ns2["a SECOND namespace in another region, Premium and EMPTY"]
  clients["clients: prefer the alias endpoint so a failover needs no reconfiguration"]

  rg -->|"resource_group_name, location"| ns
  kv -->|"key_vault_key_id, BY ID"| cmk
  ns -->|"id, BY ID"| nsar
  ns -->|"id, BY ID"| cmk
  ns -->|"id, BY ID"| pe
  ns -->|"id as primary_namespace_id"| dr
  ns2 -->|"id as partner_namespace_id, updatable"| dr
  ns -->|"queue_ids, BY ID"| qar
  ns -->|"topic_ids, BY ID"| tar
  nsar -->|"id as alias_authorization_rule_id, else ROOT key is used"| dr
  dr -->|"alias connection strings"| clients
  qar -->|"least-privilege connection string"| clients
  tar -->|"least-privilege connection string"| clients
  ra -->|"Data Sender or Data Receiver: no key to leak"| ns

  classDef me fill:#0078D4,stroke:#004578,color:#fff;
  classDef keystone fill:#004578,stroke:#001f3f,color:#fff;
  classDef sib fill:#eef2f7,stroke:#b8c4d0,color:#1b1b1b;
  class ns keystone;
  class nsar,qar,tar,cmk,dr me;
  class rg,kv,ra,ns2,clients,pe sib;
```

## 🧬 What this module builds

```mermaid
flowchart TB
  notbackup["NOT A BACKUP: geo-DR replicates the TOPOLOGY, not the messages. In-flight messages are LOST at failover."]
  notauto["NOT AUTOMATIC: a failover is an explicit operation performed outside Terraform"]
  alias["name IS the alias DNS name clients connect to: force-new and globally unique"]
  value["the alias indirection is the whole value: a failover needs no client reconfiguration"]
  prim["primary_namespace_id: force-new"]
  partner["partner_namespace_id: NOT force-new, which is the re-pairing path"]
  prereq["both namespaces Premium, different regions, and the SECONDARY must be EMPTY"]
  stale["AFTER A FAILOVER Terraform's view is STALE: the service swapped the roles"]
  fix["recovery is remove plus re-import, a STATE operation, not a config edit"]
  ruleid["alias_authorization_rule_id left null means the alias strings carry RootManageSharedAccessKey"]
  emit["so uses_root_manage_key is emitted as a derived boolean to make that visible"]
  this["terraform-azurerm-servicebus-namespace-disaster-recovery-config"]
  res["azurerm_servicebus_namespace_disaster_recovery_config.this"]
  creds["4 SENSITIVE outputs: the two alias connection strings plus the two ROOT manage keys"]

  notbackup -->|"read this first"| this
  notauto -->|"read this too"| this
  alias -->|"identity"| this
  value -->|"why use it"| alias
  prim -->|"the source"| this
  partner -->|"the target"| this
  prereq -->|"service constraints"| partner
  stale -->|"the operational trap"| partner
  fix -->|"how to recover"| stale
  ruleid -->|"credential scope"| this
  emit -->|"review surface"| ruleid
  this -->|"creates"| res
  res -->|"emits"| creds

  classDef me fill:#0078D4,stroke:#004578,color:#fff;
  classDef keystone fill:#004578,stroke:#001f3f,color:#fff;
  classDef sib fill:#eef2f7,stroke:#b8c4d0,color:#1b1b1b;
  class this me;
  class res keystone;
  class notbackup,notauto,alias,value,prim,partner,prereq,stale,fix,ruleid,emit,creds sib;
```

**Resource inventory**

| Resource | Count | Notes |
|---|---|---|
| `azurerm_servicebus_namespace_disaster_recovery_config.this` | 1 | The keystone. This resource type does not support tags, so the module carries only `timeouts` in its universal tail. |

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/azurerm` | `~> 4.0` |
| Provider block | **None in this module.** The caller configures `provider "azurerm"`, including the mandatory `features {}` block, and supplies authentication. |

**Schema notes that bite** — confirmed against the live provider schema:

- **`name` is force-new *and* it is the alias DNS name.** Clients connect to `<name>.servicebus.windows.net`, so changing it destroys the alias and reconfigures every client. It must also be globally unique, like a namespace name.
- **`primary_namespace_id` is force-new. `partner_namespace_id` is not** — that asymmetry is the re-pairing path, used to break a pairing and point the alias at a different secondary.
- **The secondary namespace must be empty** of queues and topics when the pairing is created. Creating the topology on the secondary first is the most common first-attempt failure.
- **Both namespaces must be Premium** and in **different regions**.
- **After a failover the service has swapped the roles**, so `primary_namespace_id` no longer describes reality. Terraform will try to restore the original arrangement on the next apply. Recovery is a state operation, not a configuration edit.
- **Deleting this resource breaks the pairing and destroys the alias**, so every client connected via the alias loses its endpoint. That is a client-visible event, not a quiet cleanup.
- **`alias_authorization_rule_id` defaults to null**, in which case the alias connection strings carry `RootManageSharedAccessKey`.
- **Pairing and unpairing are slow** relative to most Service Bus operations, because the service replicates the topology. Raise `create` and `delete` for a namespace with many entities.
- **This resource type does not support `tags`.**

## 🔑 Required Azure RBAC Roles / Permissions

Least privilege, at the smallest scope that works:

| Scope | Role / permission | Why |
|---|---|---|
| The **primary** namespace | **Azure Service Bus Data Owner**, or a custom role with `Microsoft.ServiceBus/namespaces/disasterRecoveryConfigs/write` and `.../delete` | Creating and breaking the pairing is a write against the primary. |
| The **secondary** namespace | The same write permission | The service validates and writes to both sides of the pairing. |
| The authorization rule supplied as `alias_authorization_rule_id` | Read on that rule (`.../authorizationRules/read`) | The service resolves the rule to build the alias connection strings. |
| To perform a **failover** | `Microsoft.ServiceBus/namespaces/disasterRecoveryConfigs/failover/action` on the secondary | ℹ️ Not exercised by Terraform — a failover is an explicit operation outside it. Grant it separately, to whoever runs the drill. |

> ⚠️ Note the operational consequence: whoever can apply this configuration can also **break the pairing and destroy the alias**, which disconnects every client using the alias endpoint. Scope the role accordingly, and treat a plan that destroys this resource as a change requiring sign-off.

## Azure Prerequisites

- The **`Microsoft.ServiceBus`** resource provider registered on the subscription.
- **Two existing Service Bus namespaces**, both **Premium** SKU. Geo-DR is not available on Standard or Basic.
- The two namespaces in **different regions** — that is the point, and the service enforces it.
- The **secondary namespace empty** of queues and topics. Provision its entities *after* the pairing, or let the pairing replicate them from the primary.
- A globally unique alias name available. It occupies the same DNS namespace as namespace names.
- Recommended: a namespace authorization rule to pass as `alias_authorization_rule_id`, so the alias does not fall back to the root manage key.
- ℹ️ If the namespaces use customer-managed keys, each needs its own key configuration — the pairing does not propagate one.

## 📁 Module Structure

```
terraform-azurerm-servicebus-namespace-disaster-recovery-config/
├── providers.tf   # required_version + the pinned azurerm provider. No provider block.
├── variables.tf   # name (the alias), primary/partner namespace IDs, alias_authorization_rule_id, timeouts
├── main.tf        # the keystone azurerm_servicebus_namespace_disaster_recovery_config.this
├── outputs.tf     # id, name, the two namespace IDs, the rule ID, uses_root_manage_key, 4 sensitive credentials
├── README.md      # this document
├── SCOPE.md       # the cross-module contract
├── LICENSE        # MIT
└── .gitignore
```

## ⚙️ Quick Start

```hcl
provider "azurerm" {
  features {}
}

module "sb_geo_dr" {
  source                      = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-disaster-recovery-config.git?ref=v1.0.0"

  name                        = "sb-payments" # becomes sb-payments.servicebus.windows.net
  primary_namespace_id        = var.sb_primary_id
  partner_namespace_id        = module.sb_secondary.id

  alias_authorization_rule_id = module.sb_alias_rule.id # else the ROOT manage key is used
}
```

> ℹ️ The caller configures the provider, its authentication, and the mandatory `features {}` block. This module declares none of them.

> ⚠️ `name` is force-new and externally visible. Choose it as a permanent client-facing endpoint name, not an internal label.

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source module |
|---|---|---|
| `name` | `string` | caller decision — force-new, globally unique, becomes the alias DNS name |
| `primary_namespace_id` | `string` | `terraform-azurerm-servicebus-namespace` → `id` |
| `partner_namespace_id` | `string` | a second `terraform-azurerm-servicebus-namespace` → `id` |
| `alias_authorization_rule_id` | `string` | `terraform-azurerm-servicebus-namespace-authorization-rule` → `id` |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `id` | The config's Resource ID. | dependent resources, imports |
| `name` | The alias DNS name. | client configuration, DNS documentation |
| `primary_namespace_id` / `partner_namespace_id` | The two sides of the pairing. | runbooks, review |
| `alias_authorization_rule_id` | The rule backing the alias strings, or null. | governance review |
| `uses_root_manage_key` | Derived boolean — `true` is the value to fix. | policy checks, review |
| `primary_connection_string_alias` / `secondary_connection_string_alias` | 🔒 Sensitive. The alias endpoints clients should use. | application configuration |
| `default_primary_key` / `default_secondary_key` | 🔒 Sensitive. The `RootManageSharedAccessKey` keys. | avoid — prefer a scoped rule |

## 📚 Example Library

The examples below reference existing resources by ID or name rather than creating them; this module owns only
its own resource. Those references are declared inputs:

```hcl
variable "sb_central_id" {
  description = "id of an existing sb central that these examples reference but do not create."
  type        = string
}

variable "sb_primary_id" {
  description = "id of an existing sb primary that these examples reference but do not create."
  type        = string
}
```

The examples read the current tenant from the provider rather than hard-coding it.

```hcl
data "azurerm_client_config" "current" {}
```

<details><summary><strong>1 · The minimal correct call</strong></summary>

```hcl
module "sb_geo_dr" {
  source                      = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-disaster-recovery-config.git?ref=v1.0.0"

  name                        = "sb-payments"
  primary_namespace_id        = var.sb_primary_id
  partner_namespace_id        = module.sb_secondary.id

  alias_authorization_rule_id = module.sb_alias_rule.id
}
```

> 🔒 `alias_authorization_rule_id` is supplied here even though it is optional, because leaving it out means the alias connection strings carry the root manage key. Treat it as effectively required.
</details>

<details><summary><strong>2 · What the pairing does and does not replicate</strong></summary>

```text
Replicated   : queues, topics, subscriptions, filters, authorization rules — the TOPOLOGY
NOT replicated: the MESSAGES in those queues and topics
Lost at failover: everything in flight
```

> ⚠️ This is the single most important fact about geo-DR and it is not a limitation to work around — it is the design. After a failover the secondary has the right shape and no content. Applications must tolerate that: idempotent consumers, upstream replay, or an accepted data-loss window.

> 💡 If you need message-level durability across regions, geo-DR is the wrong tool. Publish to both regions, or make the producer replayable.
</details>

<details><summary><strong>3 · The secondary must be empty</strong></summary>

```hcl
# ✅ Correct: the secondary declares NO entities. The pairing replicates them.
module "sb_secondary" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace.git?ref=v1.0.0"

  name                = "sb-payments-west"
  resource_group_name = module.rg_west.name
  location            = "westus2"
  sku                 = "Premium"

  # no queues, no topics — deliberately
}
```

> ⚠️ Declaring the same queues on both namespaces is the most common first-attempt failure: the pairing is rejected because the secondary is not empty. Define the topology once, on the primary.

> 💡 It also avoids a subtler problem — two configurations claiming ownership of entities the service is replicating between them.
</details>

<details><summary><strong>4 · Why the alias is the whole point</strong></summary>

```hcl
# ✅ Survives a failover — the alias follows whichever namespace is primary.
resource "azurerm_key_vault_secret" "sb_endpoint" {
  name         = "sb-connection"
  value        = module.sb_geo_dr.primary_connection_string_alias
  key_vault_id = module.kv.id
}
```

```hcl
# ❌ Does NOT survive a failover — the same rule's namespace-pinned string.
value = module.sb_alias_rule.primary_connection_string
```

> 💡 A client using an alias string keeps working after a failover with no redeploy. A client using a namespace-specific string points at a region that may be gone. If you go to the trouble of pairing namespaces, make sure the clients actually use the alias — otherwise you have paid for geo-DR and kept the outage.

> 🔒 **Better than either:** an authorization rule module also emits alias forms of its own connection strings, which are populated once the namespace is paired. `module.sb_alias_rule.primary_connection_string_alias` survives a failover *and* carries only that rule's permissions — where this module's `primary_connection_string_alias` carries whatever `alias_authorization_rule_id` points at, and the root manage key when it points at nothing.

> ℹ️ Those alias forms are empty until the pairing exists, so the dependency runs the other way round: create the pairing, then read them.
</details>

<details><summary><strong>5 · Scoping the alias credentials</strong></summary>

```hcl
module "sb_alias_rule" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-authorization-rule.git?ref=v1.0.0"

  name         = "alias-app"
  namespace_id = var.sb_primary_id

  listen = true
  send   = true
  # manage stays false
}

module "sb_geo_dr" {
  source                      = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-disaster-recovery-config.git?ref=v1.0.0"

  name                        = "sb-payments"
  primary_namespace_id        = var.sb_primary_id
  partner_namespace_id        = module.sb_secondary.id
  alias_authorization_rule_id = module.sb_alias_rule.id
}
```

> 🔒 Without this, the alias connection strings carry `RootManageSharedAccessKey` — a credential that can delete every queue and topic in the namespace. That is a wildly over-privileged credential to hand a messaging client, and it is the default only because the service must pick something.

> ℹ️ The rule has to be namespace-scoped rather than entity-scoped: the alias covers the whole namespace, so an entity rule cannot back it.
</details>

<details><summary><strong>6 · Making the fallback visible in review</strong></summary>

```hcl
output "sb_dr_uses_root_key" {
  value = module.sb_geo_dr.uses_root_manage_key
}
```

```text
sb_dr_uses_root_key = false   # good
sb_dr_uses_root_key = true    # fix this: supply alias_authorization_rule_id
```

> 💡 This derived boolean exists so the over-privileged case is a value someone can assert on, rather than an absence someone has to notice. `true` is the thing to fix.
</details>

<details><summary><strong>7 · The failover, and what Terraform thinks afterwards</strong></summary>

```bash
# A failover is performed against the SECONDARY, outside Terraform.
az servicebus georecovery-alias fail-over \
  --resource-group rg-messaging-west \
  --namespace-name sb-payments-west \
  --alias sb-payments
```

```text
# The next plan, from an unchanged configuration:
  ~ resource "azurerm_servicebus_namespace_disaster_recovery_config" "this" {
      ~ primary_namespace_id = ".../sb-payments-west" -> ".../sb-payments-east" # forces replacement
    }
```

> ⚠️ **Do not apply this.** The service has swapped the roles; Terraform is proposing to undo the failover by recreating the pairing — which destroys the alias. Recovery is example 8.

> 💡 Plan a failover as an event that requires a Terraform reconciliation afterwards, and say so in the runbook. This is the trap that turns a successful failover into a second outage.
</details>

<details><summary><strong>8 · Reconciling state after a failover</strong></summary>

```bash
# The roles have swapped in the service. Realign state, do not fight it.
terraform state rm 'module.sb_geo_dr.azurerm_servicebus_namespace_disaster_recovery_config.this'
```

```hcl
# Swap the two IDs in the configuration to match reality, then re-import.
module "sb_geo_dr" {
  # ...
  primary_namespace_id = module.sb_west.id  # now the primary
  partner_namespace_id = module.sb_east.id  # now the standby
}

import {
  to = module.sb_geo_dr.azurerm_servicebus_namespace_disaster_recovery_config.this
  id = "/subscriptions/.../resourceGroups/rg-messaging-west/providers/Microsoft.ServiceBus/namespaces/sb-payments-west/disasterRecoveryConfigs/sb-payments"
}
```

> ℹ️ A **state** operation plus a configuration edit that reflects reality — not a change that asks the service to move anything. The alias name is unchanged throughout, which is why clients never noticed.

> ⚠️ Note the import ID is scoped to the namespace that is *now* primary.
</details>

<details><summary><strong>9 · Re-pairing with a different secondary</strong></summary>

```hcl
module "sb_geo_dr" {
  source                      = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-disaster-recovery-config.git?ref=v1.0.0"

  name                        = "sb-payments"
  primary_namespace_id        = var.sb_primary_id
  partner_namespace_id        = var.sb_central_id # was module.sb_secondary.id

  alias_authorization_rule_id = module.sb_alias_rule.id
}
```

> 💡 `partner_namespace_id` is **not** force-new, which is what makes this an in-place update rather than a destroy. The alias survives, so clients are unaffected — the one topology change here that is genuinely non-disruptive.

> ⚠️ The new secondary must be empty, Premium, and in a different region from the primary, exactly as at creation.
</details>

<details><summary><strong>10 · Timeouts for a large topology</strong></summary>

```hcl
module "sb_geo_dr" {
  source                      = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-disaster-recovery-config.git?ref=v1.0.0"

  name                        = "sb-payments"
  primary_namespace_id        = var.sb_primary_id
  partner_namespace_id        = module.sb_secondary.id
  alias_authorization_rule_id = module.sb_alias_rule.id

  timeouts                    = {
    create = "60m"
    delete = "60m"
  }
}
```

> ℹ️ Pairing and unpairing both replicate the topology, so a namespace with hundreds of entities takes far longer than the 30-minute defaults. A timeout during create leaves a partially-established pairing that has to be cleaned up by hand — cheaper to raise the timeout.
</details>

<details><summary><strong>11 · Destroying the pairing is client-visible</strong></summary>

```text
# module.sb_geo_dr.azurerm_servicebus_namespace_disaster_recovery_config.this will be destroyed
```

> ⚠️ This destroys the **alias**, so every client using `sb-payments.servicebus.windows.net` immediately loses its endpoint. It is not a quiet cleanup of a metadata record.

> 💡 Worth a policy check that flags any plan destroying this resource type. The most likely cause is an unintended force-new — a `name` edit, or a `primary_namespace_id` change after a failover (example 7).
</details>

<details><summary><strong>12 · The four sensitive outputs, and which to use</strong></summary>

```hcl
# ✅ Use these — they follow the alias.
module.sb_geo_dr.primary_connection_string_alias
module.sb_geo_dr.secondary_connection_string_alias

# ⚠️ Avoid these — they are RootManageSharedAccessKey.
module.sb_geo_dr.default_primary_key
module.sb_geo_dr.default_secondary_key
```

> 🔒 All four are `sensitive = true`, and all four are in Terraform state whether or not anything reads them — which is the standing argument for Entra ID with an RBAC role wherever the client can use one, since then no key exists to leak.

> ℹ️ The two `default_*_key` outputs are the root rule's keys specifically. They are emitted because the provider computes them, not because they are recommended.
</details>

<details><summary><strong>13 · Rehearsing the drill</strong></summary>

```text
1. Pair two non-production namespaces with a throwaway alias.
2. Send messages to the primary. Note the depth.
3. Fail over. Observe: entities present on the secondary, messages GONE.
4. Confirm a client on the alias string reconnects without a redeploy.
5. Confirm a client on a namespace-specific string does not.
6. Run terraform plan. Observe the replacement diff from example 7. Do NOT apply it.
7. Practise the state reconciliation from example 8.
```

> 💡 Steps 3 and 6 are the two that surprise people, and they are both cheap to rehearse and expensive to discover during an incident. Step 6 in particular: a team that fails over successfully and then applies a routine plan has caused a second, self-inflicted outage.
</details>

<details><summary><strong>14 · Both sides need their own encryption configuration</strong></summary>

```hcl
module "sb_cmk_east" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-customer-managed-key.git?ref=v1.0.0"

  namespace_id     = module.sb_east.id
  key_vault_key_id = azurerm_key_vault_key.east.id
}

module "sb_cmk_west" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-customer-managed-key.git?ref=v1.0.0"

  namespace_id     = module.sb_west.id
  key_vault_key_id = azurerm_key_vault_key.west.id
}
```

> ⚠️ The pairing replicates topology, not namespace-level configuration. A customer-managed key on the primary does not propagate to the secondary — an unencrypted-by-your-key secondary is exactly the gap a regional failover would expose.

> 💡 Use a key in a vault in the **same region** as each namespace. A single vault in the primary region puts the surviving namespace's key custody in the region you just lost.
</details>

<details><summary><strong>15 · 🏗️ End-to-end composition</strong></summary>

```hcl
provider "azurerm" {
  features {}
}

module "rg_east" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"

  name     = "rg-messaging-east"
  location = "eastus"
}

module "rg_west" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"

  name     = "rg-messaging-west"
  location = "westus2"
}

# 1 · The primary: Premium, and the ONE place the topology is declared.
module "sb_east" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace.git?ref=v1.0.0"

  name                = "sb-payments-east"
  resource_group_name = module.rg_east.name
  location            = module.rg_east.location
  sku                 = "Premium"

  queues = {
    orders = {
      name               = "orders"
      max_delivery_count = 10
    }
  }

  topics = {
    events = {
      name             = "events"
      support_ordering = true
    }
  }
}

# 2 · The secondary: Premium, different region, and EMPTY.
module "sb_west" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace.git?ref=v1.0.0"

  name                = "sb-payments-west"
  resource_group_name = module.rg_west.name
  location            = module.rg_west.location
  sku                 = "Premium"
}

# 3 · A least-privilege rule to back the alias connection strings.
module "sb_alias_rule" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-authorization-rule.git?ref=v1.0.0"

  name         = "alias-app"
  namespace_id = module.sb_east.id

  listen = true
  send   = true
}

# 4 · The pairing. This is the module.
module "sb_geo_dr" {
  source                      = "git::https://github.com/microsoftexpert/terraform-azurerm-servicebus-namespace-disaster-recovery-config.git?ref=v1.0.0"

  name                        = "sb-payments"
  primary_namespace_id        = module.sb_east.id
  partner_namespace_id        = module.sb_west.id

  alias_authorization_rule_id = module.sb_alias_rule.id

  timeouts                    = {
    create = "60m"
    delete = "60m"
  }
}

# 5 · Hand clients the ALIAS endpoint, never a namespace-specific one.
module "kv" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-key-vault.git?ref=v1.0.0"

  tenant_id = data.azurerm_client_config.current.tenant_id

  name                     = "kv-messaging-east"
  resource_group_name      = module.rg_east.name
  location                 = module.rg_east.location
  purge_protection_enabled = true
}

resource "azurerm_key_vault_secret" "sb_endpoint" {
  name         = "sb-connection"
  value        = module.sb_geo_dr.primary_connection_string_alias
  key_vault_id = module.kv.id
}

output "messaging_dr" {
  value = {
    alias                = module.sb_geo_dr.name
    endpoint             = "${module.sb_geo_dr.name}.servicebus.windows.net"
    primary              = module.sb_geo_dr.primary_namespace_id
    standby              = module.sb_geo_dr.partner_namespace_id
    uses_root_manage_key = module.sb_geo_dr.uses_root_manage_key # expect false
  }
}
```

> 🔒 What the composition gets right: the topology is declared once on the primary, the secondary is empty, the alias is backed by a listen/send rule rather than the root manage key, and clients receive the alias endpoint from a vault rather than a pinned namespace string.

> ⚠️ What it cannot do for you: replicate messages, or fail over. Both are outside Terraform. Pair this composition with the drill in example 13 and the post-failover reconciliation in example 8 — a geo-DR setup that has never been rehearsed is an assumption, not a capability.
</details>

## 📥 Inputs

| Input | Type | Default | Notes |
|---|---|---|---|
| `name` | `string` | — | **Required.** Force-new, globally unique, **and the alias DNS name**. |
| `primary_namespace_id` | `string` | — | **Required.** Force-new. |
| `partner_namespace_id` | `string` | — | **Required.** Updatable — the re-pairing path. Must be empty, Premium, different region. |
| `alias_authorization_rule_id` | `string` | `null` | 🔒 Effectively required. Null means the alias strings carry the root manage key. |
| `timeouts` | `object(...)` | `null` | `create` / `read` / `update` / `delete`. Raise for a large topology. |

<details><summary><strong>Full schemas</strong></summary>

```hcl
variable "name" {
  type = string
  # ⚠️ Force-new, globally unique, and the ALIAS DNS NAME: clients connect to
  #    <name>.servicebus.windows.net. Changing it destroys the alias and reconfigures every client.
}

variable "primary_namespace_id" {
  type = string
  # ⚠️ Force-new. After a failover the service has swapped the roles, so this no longer describes
  #    reality until the config is re-imported.
}

variable "partner_namespace_id" {
  type = string
  # ℹ️ Updatable — this is the re-pairing path.
  # ⚠️ Must be Premium, in a different region, and EMPTY of queues and topics at creation.
}

variable "alias_authorization_rule_id" {
  type    = string
  default = null
  # 🔒 Supply one. Null means the alias connection strings carry RootManageSharedAccessKey — a
  #    credential that can delete every queue and topic in the namespace.
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null
  # ⚠️ Deleting this resource breaks the pairing and DESTROYS THE ALIAS. Client-visible.
}
```
</details>

## 🧾 Outputs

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

> 🔒 Four credentials, all marked sensitive, all in Terraform state whether or not anything reads them. The two `default_*_key` outputs are emitted because the provider computes them, not because they are recommended.

## 🧠 Architecture Notes

- **The alias is the product.** Everything else — the pairing, the replication, the failover — exists so that one DNS name can outlive a region. The corollary is that geo-DR only pays off if clients actually use the alias connection string; a client holding a namespace-specific string is not protected, no matter how correct the pairing is.

- **Topology, not messages.** The service replicates queues, topics, subscriptions and rules. Messages sitting in them are not replicated and are lost at failover. This is stated in the variable descriptions, the diagram, and example 2 because it is the assumption that most often goes unexamined until the failover.

- **The force-new asymmetry is deliberate and useful.** `name` and `primary_namespace_id` are force-new; `partner_namespace_id` is not. That means changing the secondary is an in-place update that preserves the alias — the one topology change here that clients never see. Editing either of the other two destroys and recreates the alias.

- **The post-failover state problem is the sharpest edge.** After a failover the service has swapped the roles, so an unchanged configuration now describes the arrangement backwards. The next plan proposes a replacement that would undo the failover and destroy the alias. Recovery is a state operation — `state rm` plus a re-import against the new primary — not a configuration change. A geo-DR runbook that does not include that step is incomplete.

- **`uses_root_manage_key` is a derived output rather than a validation.** The module could refuse a null `alias_authorization_rule_id`, but a null is legal and occasionally intentional during a first pairing. Emitting the posture as a boolean makes the over-privileged case something a policy check or a reviewer can assert on, without blocking a legitimate call.

- **The alias rule must be namespace-scoped.** The alias covers the whole namespace, so a queue- or topic-scoped rule cannot back it. This is the one place in this family where the namespace-scoped authorization rule is the correct choice rather than the fallback.

- **No `tags`.** This resource type does not support them, so the module's universal tail carries only `timeouts`. Tag the namespaces instead.

- **Pairing is slow.** Create and delete both replicate the topology, so the 30-minute defaults are thin for a namespace with many entities, and a create timeout leaves a half-established pairing to clean up by hand.

## 🧱 Design Principles

| Concern | Secure default (empty call) | Opt-out (caller must type it) |
|---|---|---|
| Alias credential scope | disclosed and surfaced: `uses_root_manage_key` reports the root-key fallback | leave `alias_authorization_rule_id` null, knowingly |
| Secrets in configuration | none — the module takes only IDs | — |
| Secrets in outputs | all four credentials `sensitive = true` | — |
| Key re-emission | the alias strings are emitted because they are the module's purpose; nothing else secret is added | — |
| Destructive change | documented as client-visible, with the force-new fields called out | — |
| Recovery posture | the failover-and-reconcile path is documented rather than left to be discovered | — |
| Identity | Entra ID with an RBAC role is named as the alternative to SAS wherever a client supports it | use SAS keys |

- Before applying: confirm both namespaces are Premium, in different regions, and that the **secondary is empty**.
- Before applying: confirm `alias_authorization_rule_id` is supplied, and that the rule it points at is not a `manage` rule.
- Before applying: confirm the `name` is the permanent client-facing endpoint you want — it is force-new and globally unique.
- Before applying: read any plan that destroys or replaces this resource as a client-visible outage, not a metadata change.

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
```

- Pin the source to a tag — `?ref=v1.0.0` — never a branch.
- Plan-only from here. A human applies from CI.
- ⚠️ Review every plan touching this resource for a **replacement**. A replacement destroys the alias.
- ⚠️ A failover is performed outside Terraform, and requires a state reconciliation afterwards (example 8). Put that step in the incident runbook, not only in this document.
- Raise `create` / `delete` timeouts before pairing a namespace with a large topology.

## 🧪 Testing

`terraform validate` and `terraform fmt -check` are the offline gate. They confirm:

- `name`, `primary_namespace_id` and `partner_namespace_id` are present and typed `string`;
- `alias_authorization_rule_id` is a `string` where supplied;
- the `timeouts` value is an object of Go duration strings - but note that a key the type does not declare is SILENTLY DISCARDED rather than refused, so a misspelling here produces no error anywhere and the provider default quietly applies;
- the module declares no `provider` block.

What only `plan` and `apply` exercise:

- whether both namespaces are **Premium** — Standard and Basic reject the pairing;
- whether they are in **different regions**;
- whether the secondary is **empty** — the most common first-attempt failure, and it is not visible offline;
- whether the alias `name` is globally available;
- whether the supplied authorization rule exists on the primary namespace;
- whether the pairing completes inside the `create` timeout.

Not exercised by Terraform at all: the failover itself, and therefore the post-failover state drift. Example 13 is the test for those.

## 💬 Example Output

```text
Outputs:

alias_authorization_rule_id       = "/subscriptions/00000000-.../namespaces/sb-payments-east/authorizationRules/alias-app"
default_primary_key               = <sensitive>
default_secondary_key             = <sensitive>
id                                = "/subscriptions/00000000-.../namespaces/sb-payments-east/disasterRecoveryConfigs/sb-payments"
name                              = "sb-payments"
partner_namespace_id              = "/subscriptions/00000000-.../namespaces/sb-payments-west"
primary_connection_string_alias   = <sensitive>
primary_namespace_id              = "/subscriptions/00000000-.../namespaces/sb-payments-east"
secondary_connection_string_alias = <sensitive>
uses_root_manage_key              = false
```

> 💡 `uses_root_manage_key = false` is the line to check in review. `true` means the alias strings carry a credential that can delete the namespace's entities.

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Pairing fails: the secondary is not empty | Queues or topics were declared on the secondary namespace. | Declare the topology only on the primary; let the pairing replicate it (example 3). |
| "Geo-disaster recovery is not supported" | One or both namespaces are Standard or Basic. | Both must be Premium. |
| Pairing rejected on region grounds | Both namespaces are in the same region. | The secondary must be in a different region. |
| The alias name is rejected | It is globally unique, in the same DNS namespace as namespace names. | Choose another name — and remember it is force-new once chosen. |
| Create times out, leaving a partial pairing | Topology replication exceeded the 30-minute default. | Clean up the partial config, raise `create`, retry (example 10). |
| After a failover, plan proposes replacing the config | The service swapped the roles; the configuration now describes the old arrangement. | **Do not apply.** Reconcile state (example 8). |
| Applying that plan destroyed the alias | The replacement was applied. | Recreate the pairing with the same `name`; clients using the alias were disconnected until it returned. |
| Messages missing after a failover | Geo-DR replicates topology, not messages. | Expected. Design for replay or an accepted loss window (example 2). |
| Clients did not reconnect after a failover | They hold namespace-specific connection strings, not alias strings. | Distribute `primary_connection_string_alias` (example 4). |
| `uses_root_manage_key` is `true` | `alias_authorization_rule_id` was left null. | Supply a least-privilege namespace rule (example 5). |
| An entity-scoped rule is rejected for the alias | The alias covers the whole namespace. | Use a namespace-scoped authorization rule. |
| Changing `name` proposes a replacement | It is force-new. | Expected, and client-visible. Keep the name permanent. |
| Changing the partner is an in-place update | `partner_namespace_id` is not force-new. | Expected — this is the re-pairing path (example 9). |
| The secondary is not protected by a customer-managed key | Namespace-level configuration is not replicated. | Give each namespace its own key configuration (example 14). |

## 🔗 Related Docs

- [`azurerm_servicebus_namespace_disaster_recovery_config`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/servicebus_namespace_disaster_recovery_config) — provider documentation for this resource.
- [`azurerm_servicebus_namespace`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/servicebus_namespace) — the namespaces on either side of the pairing.
- [`azurerm_servicebus_namespace_authorization_rule`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/servicebus_namespace_authorization_rule) — the rule that backs the alias connection strings.
- [Service Bus geo-disaster recovery](https://learn.microsoft.com/azure/service-bus-messaging/service-bus-geo-dr) — what the service replicates, and how a failover is performed.
- Sibling modules: `terraform-azurerm-servicebus-namespace`, `terraform-azurerm-servicebus-namespace-authorization-rule`, `terraform-azurerm-servicebus-namespace-customer-managed-key`, `terraform-azurerm-key-vault`.
- This module's [`SCOPE.md`](./SCOPE.md).

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
