# Rebuild a private endpoint setup in Terraform

### Infrastructure as code from zero, step by step

This tutorial rebuilds the network and storage from the [private endpoint lab](https://github.com/W0rmsp17/azlab-04-private-endpoint) as **Terraform** code: a VNet with two subnets, a storage account with public access off, a private endpoint and a private DNS zone. If you've never written Terraform, this is written for you.

By the end you'll have:

- A small Terraform project you can `apply` to build everything, and `destroy` to remove it.
- An understanding of providers, resources, references between resources, and **state**.
- The same infrastructure as the portal lab, rebuilt in minutes instead of an evening.

> **Learning by prediction.** At a few points you'll see a *Stop and predict* box. Make a guess before you run the step, then open the answer.

---

## Contents

1. [What Terraform is](#1-what-terraform-is)
2. [Set up the project](#2-set-up-the-project)
3. [Your first resource](#3-your-first-resource)
4. [Network](#4-network)
5. [Storage account](#5-storage-account)
6. [Private endpoint and private DNS](#6-private-endpoint-and-private-dns)
7. [Destroy and rebuild](#7-destroy-and-rebuild)
8. [Troubleshooting](#8-troubleshooting)
9. [Clean-up](#9-clean-up)

Before you clean up, [check yourself](#check-yourself) with five exam-style questions.

---

## 1. What Terraform is

**Terraform** is an infrastructure-as-code tool. You describe the infrastructure you want in files written in **HCL** (HashiCorp Configuration Language; it looks a little like JSON, but friendlier), and Terraform makes Azure match.

What makes it more than a deployment script is **state**: a file where Terraform records everything it has built. Each run, it compares three things: your code, its state, and what actually exists in Azure. Then it changes **only the difference**. Run it twice with no code changes and the second run does nothing.

Three words you'll meet straight away:

| Term | What it is |
| --- | --- |
| **Provider** | A plugin that teaches Terraform to talk to one platform. Terraform itself is just an engine; `azurerm` is the Azure plugin. It signs in (using your `az login`), knows every Azure resource type and its settings, and makes the API calls. AWS, GitHub and others each have their own provider. |
| **Resource** | One thing you want to exist, such as a resource group or a storage account. |
| **State** | Terraform's record of what it built: an index of every resource it manages, mapped to the real Azure ID. Anything you click up in the portal isn't in it, so Terraform doesn't know or touch it. |

And the loop you'll repeat all lab: **`plan`** (show what would change) → **`apply`** (do it) → and at the end, **`destroy`** (remove everything it built).

**Code vs state.** Your `.tf` files are the instructions: what you want. State is the receipt: what was built. You change the code, never the state file by hand. If someone changes a resource in the portal, the next `plan` spots the difference (called **drift**) and offers to put it back.

## 2. Set up the project

**You'll need:**

- **Terraform CLI.** Check with `terraform -version` (this lab used 1.17).
- **Azure CLI**, signed in to the right tenant: `az login --tenant <tenant-id>`. Terraform borrows this sign-in, so make sure it's the tenant you mean to build in.
- **VS Code** (or any editor), opened on the repo folder. Terraform works on whichever folder you run it from, so if your clone is nested (`repo/repo`), open the **inner** one.

### Keep secrets out of Git

Before running anything, add a `.gitignore`. Terraform creates files locally that must never reach a public repository:

```gitignore
.terraform/
*.tfstate*
*.tfvars
```

| Line | What it ignores | Why |
| --- | --- | --- |
| `.terraform/` | The folder where `terraform init` downloads providers | Large, machine-specific and re-downloadable |
| `*.tfstate*` | `terraform.tfstate` and its backup, `terraform.tfstate.backup` | State records every resource Terraform built, and values such as storage account keys are written into it **in plain text** |
| `*.tfvars` | Variable value files | Where people often put secrets or environment-specific values |

The trailing `*` on `*.tfstate*` matters: without it, the backup file slips through.

Do **commit** `.terraform.lock.hcl` when it appears: it pins the exact provider versions so everyone gets the same build.

If you started from a Python `.gitignore` template, just add the Terraform lines beneath the existing ones. `.terraform` works with or without the trailing slash.

![.gitignore with the Terraform lines added](images/02-gitignore.png)

## 3. Your first resource

Terraform reads **every `.tf` file in the folder** as one, so file names are just for you. A common split: `providers.tf` for setup, `main.tf` for resources, and later `variables.tf` and `outputs.tf`.

### `providers.tf`: which plugin, and which subscription

```hcl
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.0"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id = "<your-subscription-id>"
}
```

| Line | Meaning |
| --- | --- |
| `terraform { }` | Settings for Terraform itself, not Azure |
| `required_providers` | The shopping list of plugins this project needs |
| `source = "hashicorp/azurerm"` | Where to download it from in the Terraform Registry |
| `version = "~> 5.0"` | Any 5.x, never 6.0: you get fixes, but a new major version can't break your code without warning |
| `provider "azurerm" { }` | How to use the plugin |
| `features {}` | Required by the Azure provider; leave it empty |
| `subscription_id` | Which subscription to build in (required), so you never build into the wrong one by accident |

### `terraform init`

Run it from the project folder. It downloads the provider into `.terraform/` and creates **`.terraform.lock.hcl`**, which pins the exact version it chose. Commit the lock file; unlike state, it's safe and useful.

### `main.tf`: the first resource

```hcl
resource "azurerm_resource_group" "rg" {
  name     = "azlab-05-terraform"
  location = "australiasoutheast"
}
```

The first line has three parts: **`resource`** ("build this"), the **type** (`azurerm_resource_group`), and a **local name** (`rg`) that only your code uses, so other resources can refer to it as `azurerm_resource_group.rg`. Azure never sees `rg`. Inside, `name` is the real name in the portal and `location` is the region, lowercase with no spaces.

![main.tf with the resource group; terraform.tfstate greyed out because .gitignore excludes it](images/03-main-tf.png)

Notice `terraform.tfstate` greyed out in the explorer: that's the `.gitignore` working.

### `plan`, then `apply`

`terraform plan` shows what would happen without changing anything. `terraform apply` shows the plan again and only goes ahead when you type `yes`.

![terraform apply: 1 to add, 0 to change, 0 to destroy](images/03-apply-plan.png)

- **`1 to add`**: state is empty, so as far as Terraform knows, nothing exists yet.
- **`id = (known after apply)`**: Azure only hands over the ID once the resource is built.

<details>
<summary><b>Stop and predict:</b> the resource group now exists. Run <code>terraform plan</code> again. What does it say?</summary>

**`No changes. Your infrastructure matches the configuration.`** State says it exists, Azure agrees, and the code matches, so there's nothing to do. Run it as often as you like: that's what clicking through the portal or a one-off script can't give you.

![terraform plan: No changes](images/03-plan-no-changes.png)
</details>

## 4. Network

### How one resource points at another

This is the idea everything else builds on. Instead of typing a value twice, you **point at** another resource:

```
azurerm_resource_group . rg . location
└──── type ─────────┘   └┬┘  └──┬───┘
                    nickname  attribute
```

| Rule | Example |
| --- | --- |
| A pointer is **type, nickname, attribute**, joined by dots | `azurerm_resource_group.rg.name` |
| You need the type, not just the nickname: nicknames only have to be unique *within a type*, so a resource group and a VNet could both be called `main` | `rg.name` on its own fails |
| **Quotes mean literal text; no quotes mean "look it up"** | `"australiasoutheast"` vs `azurerm_resource_group.rg.location` |
| Strings go in quotes; numbers, `true`/`false` (lowercase) and pointers don't | `false`, not `"false"` or `False` |
| A list goes in square brackets, even with one item | `["10.0.0.0/16"]` |
| The `{` must be on the same line as the `resource` line | `resource "..." "vnet" {` |

**Why bother pointing?** Two reasons. Change the region once and everything follows, instead of editing ten lines and missing one. And a pointer tells Terraform that the VNet **depends on** the resource group, so it builds the group first. Typed-out text doesn't tell it that. Because of this, the order of blocks in a file, and of lines inside a block, doesn't matter: Terraform works the order out from the pointers.

### The VNet

```hcl
resource "azurerm_virtual_network" "vnet" {
  name                = "azlab-05-vnet"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  address_space       = ["10.0.0.0/16"]
}
```

`address_space` holds **only the VNet's whole range**, the /16. The subnets are carved out of it as their own resources.

### The subnets

```hcl
resource "azurerm_subnet" "func" {
  name                 = "azlab-05-snet-func"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.0.0/24"]
}

resource "azurerm_subnet" "pe" {
  name                 = "azlab-05-snet-pe"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/27"]
}
```

- Each subnet needs **its own nickname** (`func`, `pe`), so other resources can point at the right one.
- The nickname doesn't put a subnet in a VNet; the `virtual_network_name` line does.
- **No `location`**: a subnet lives wherever its VNet is. Add one and `plan` fails with *An argument named "location" is not expected here*.
- You *can* write subnets inline inside the VNet block, but separate blocks are the norm, because other resources need to point at a subnet's ID (`azurerm_subnet.pe.id`). Don't mix both styles in one VNet, or they fight.

**Plan:** `2 to add`. The resource group and VNet already exist, so only the subnets are new.

### Reading the plan's symbols

| Symbol | Meaning |
| --- | --- |
| `+` | Create |
| `~` | Update in place (the resource stays; a setting changes) |
| `-` | Destroy |
| `-/+` | Destroy and re-create (a setting that can't be changed in place) |

Always check the symbols before typing `yes`. A `-/+` on something holding data means that data is gone.

<details>
<summary><b>Stop and predict:</b> you typed the two subnets' ranges the wrong way round, already applied, and now swap them back. The plan shows <code>~</code> (update in place) for both. Does the apply work?</summary>

![terraform apply plan: both subnets updated in place, swapping their address prefixes](images/04-subnet-swap-plan.png)

**No: `400 Bad Request`.** Terraform updates one subnet at a time. Moving `func` onto `10.0.0.0/24` while `pe` is still sitting on part of it makes them overlap for a moment, and Azure never allows overlapping subnets, even briefly. The plan looked fine because Terraform only checks your code, not what Azure will accept.

**Fix (when the subnets are empty):** comment out both subnet blocks (`#` at the start of each line, or wrap them in `/* */`) and `apply`: that destroys them.

![Both subnet blocks wrapped in /* */](images/04-subnets-commented-out.png)

The plan now shows both subnets **will be destroyed**, *because ... is not in configuration*. That's the heart of how Terraform works: delete a block from the code, and the resource is deleted from Azure.

![terraform plan: azurerm_subnet.func and azurerm_subnet.pe will be destroyed](images/04-subnets-destroy-plan.png)

Then uncomment them with the right ranges and `apply` again. Alternatively, move one subnet to a spare range first, apply, then move both into place.

**The lesson:** a clean plan doesn't guarantee a clean apply. `plan` checks your configuration; Azure's rules are only checked when Terraform actually makes the call.
</details>

**Comments** in Terraform: `#` (most common) or `//` for one line, `/* ... */` for several.

## 5. Storage account

The same hardening as the portal lab, as code:

```hcl
resource "azurerm_storage_account" "sa" {
  name                      = "azlab05storage"
  location                  = azurerm_resource_group.rg.location
  resource_group_name       = azurerm_resource_group.rg.name
  account_tier              = "Standard"
  account_replication_type  = "LRS"
  public_network_access     = "Disabled"
  shared_access_key_enabled = false
}
```

| Argument | Portal equivalent |
| --- | --- |
| `name` | Storage account name: lowercase letters and numbers only, no hyphens, unique across all of Azure |
| `account_tier` | Performance: `"Standard"` (capital S) |
| `account_replication_type` | Redundancy: `"LRS"` |
| `public_network_access` | Public network access: `"Disabled"` |
| `shared_access_key_enabled` | Allow storage account key access: `false` |

> **Version 5 change.** The older `public_network_access_enabled = false` still works but warns that it's deprecated in favour of `public_network_access`, and will be removed in version 6. Read warnings: they tell you what replaces the old setting.

The plan for a storage account is long, because it lists every setting with its default. You only set the ones you care about.

The private endpoint isn't a setting on the account here: it's its own resource (section 6).

## 6. Private endpoint and private DNS

### The private DNS zone

```hcl
resource "azurerm_private_dns_zone" "dns" {
  name                = "privatelink.blob.core.windows.net"
  resource_group_name = azurerm_resource_group.rg.name
}
```

- The **name isn't yours to choose**. Each storage service has a fixed zone name that Azure's DNS looks for: `privatelink.blob.core.windows.net` for blob (file would be `privatelink.file.core.windows.net`, and so on).
- **No `location`**: private DNS zones are global.

### The link between the zone and the VNet

The link is what lets the VNet **see** the zone. Without it, lookups from inside the VNet still return the storage account's public IP (the portal lab's DNS bonus broke exactly this). It's a separate resource because one zone can be linked to many VNets; in a hub-and-spoke network, one zone is linked to every spoke.

```hcl
resource "azurerm_private_dns_zone_virtual_network_link" "plink" {
  name                  = "azlab-05-vnet-link"
  private_dns_zone_id   = azurerm_private_dns_zone.dns.id
  virtual_network_id    = azurerm_virtual_network.vnet.id
}
```

This is the first resource that joins **two other resources**, so read it slowly:

| Line | Points at | Why |
| --- | --- | --- |
| `name` | (literal text) | Any name you like |
| `private_dns_zone_id` | the zone's **ID** | "Link *this* zone..." |
| `virtual_network_id` | the VNet's **ID** | "...to *this* VNet" |

**`.name` or `.id`?** Look at the argument's own name. Arguments ending in `_name` (like `resource_group_name`, `virtual_network_name`) want a name; arguments ending in `_id` want an ID. An ID is the full Azure path (`/subscriptions/.../resourceGroups/.../providers/...`), so it already says which resource group the zone is in. That's why the link, in version 5, takes **no `resource_group_name`**: add one and you get *An argument named "resource_group_name" is not expected here*.

**"It doesn't have an ID yet."** You never write an ID. Azure assigns it when the resource is built, which is why the plan shows `id = (known after apply)`. You just point at it, and Terraform fills it in, building the zone and VNet before the link.

> **Tip:** install the **HashiCorp Terraform** extension in VS Code. It autocompletes resource types (`azurerm_` then Ctrl+Space) and the arguments inside a block, and underlines missing required arguments, such as *Required attribute "virtual_network_id" not specified*.

### The private endpoint

The endpoint gives the **storage account** a private IP inside the `pe` subnet. (It's for storage, not for the function: the function just uses that private IP.)

```hcl
resource "azurerm_private_endpoint" "blob" {
  name                = "azlab-05-pe-blob"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  subnet_id           = azurerm_subnet.pe.id

  private_service_connection {
    name                           = "azlab-05-blob-conn"
    is_manual_connection           = false
    private_connection_resource_id = azurerm_storage_account.sa.id
    subresource_names              = ["blob"]
  }
}
```

This is the first resource with a **nested block**: a block inside a block, with no `=` before the `{`, like `features {}` in the provider. Nested blocks have no nickname; only top-level resources do.

| Line | Portal equivalent | Notes |
| --- | --- | --- |
| `subnet_id` | Virtual Network tab: subnet | The **PE** subnet, by ID (it ends in `_id`) |
| `private_service_connection { }` | Resource tab | Required: without it, *Too few blocks specified* |
| `name` (inside) | | A label for the connection; anything you like |
| `is_manual_connection = false` | | You own the storage account, so the connection is approved automatically |
| `private_connection_resource_id` | Resource | Which resource gets the private IP: the storage account's ID |
| `subresource_names = ["blob"]` | Target sub-resource | A storage account has several services (blob, file, queue, table); an endpoint opens one |

<details>
<summary><b>Stop and predict:</b> apply this. In the portal lab, an A record appeared in the private DNS zone. Nothing in this block mentions the zone. Is there an A record now?</summary>

**No.** The endpoint and its private IP exist, but the zone is empty. In the portal, saying **Yes** to *Integrate with private DNS zone* quietly added one more piece. Terraform makes you write it: a second nested block, **`private_dns_zone_group`**.
</details>

### The DNS zone group

Add it inside the endpoint block, after `private_service_connection` closes (beside it, not inside it):

```hcl
  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [azurerm_private_dns_zone.dns.id]
  }
```

- `name`: a label; `default` is what the portal uses.
- `private_dns_zone_ids`: which zone(s) to register the endpoint's A record in. It's a **list** (square brackets) of zone IDs, pointing at the zone, not at a record: the A record is created for you, and removed again if the endpoint is.

The complete block:

![The finished azurerm_private_endpoint block with both nested blocks](images/06-private-endpoint-block.png)

The plan is an **update in place** (`~`): the endpoint stays, and the zone group is added to it. Terraform fills in the zone's long ID for you.

![terraform apply: private endpoint updated in place, adding private_dns_zone_group](images/06-dns-zone-group-plan.png)

After the apply, open the zone's **Recordsets**. The A record is there, pointing the storage account's name at the endpoint's private IP: **`10.0.1.4`**, the first address Azure hands out in `10.0.1.0/27` (it keeps `.0` to `.3`).

![privatelink.blob.core.windows.net record sets: A record azlab05storage → 10.0.1.4](images/06-a-record.png)

That's the whole private endpoint setup from the portal lab, rebuilt as code.

## 7. Destroy and rebuild

<!-- TODO -->

---

## 8. Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| *An argument named "location" is not expected here* | Subnets, private DNS zones and links don't take a location | Remove the line |
| *A reference to a resource type must be followed by at least one attribute access* | A value Terraform read as a pointer, such as `False` with a capital F | Use lowercase `false`; put text in quotes |
| *Failed to recognize the value of number literal* | An IP range without quotes | `["10.0.0.0/16"]` |
| Deprecation warning on `public_network_access_enabled` | Renamed in version 5 | `public_network_access = "Disabled"` |
| `400` when swapping subnet ranges | The ranges overlap mid-update | Remove and re-add the subnets, or step through a spare range (section 4) |

## Check yourself

<!-- TODO -->

## 9. Clean-up

<!-- TODO -->

---

### Licence

[MIT](LICENSE)
