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

<!-- TODO -->

## 5. Storage account

<!-- TODO -->

## 6. Private endpoint and private DNS

<!-- TODO -->

## 7. Destroy and rebuild

<!-- TODO -->

---

## 8. Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |

## Check yourself

<!-- TODO -->

## 9. Clean-up

<!-- TODO -->

---

### Licence

[MIT](LICENSE)
