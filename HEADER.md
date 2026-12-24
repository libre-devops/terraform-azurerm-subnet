<!--
  This is the template for every Libre DevOps Terraform module. When you create a module from it:
    - replace the title, tagline, and the CI workflow / repo name in the badge URLs
    - replace the resources in main.tf, and the variables, outputs, and examples to match
    - run `just docs` (or Sort-LdoTerraform.ps1) to regenerate the section between the markers
-->
<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform Azure Subnet

Adds subnets to an **existing** Azure virtual network, with each subnet's optional NSG and route table
associations. The standalone companion to the network module: it shares the same subnet schema and
delegation lookup, for when subnets are owned by a different stack than the vnet.

[![CI](https://github.com/libre-devops/terraform-azurerm-subnet/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azurerm-subnet/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azurerm-subnet?sort=semver&label=release)](https://github.com/libre-devops/terraform-azurerm-subnet/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azurerm-subnet)](./LICENSE)

---

## Overview

The same subnet schema as the network module, but for an existing vnet: pass the `virtual_network_id`
(the resource group and vnet name are parsed from it), a map of subnets, and optional `nsg_associations`
/ `route_table_associations` (subnet-name-keyed maps, so ids may be computed in the same apply). Each
subnet sets its prefixes, service endpoints (`service_endpoint`, a list of `{ service,
network_identifier }`), delegations (name the service; the actions are looked up from
`subnet_delegation_actions`), and policy flags. Secure subnet defaults match the network module
(`private_endpoint_network_policies = "Enabled"`, `default_outbound_access_enabled = false`). Pairs
naturally with the subnet-calculator module, whose `network_subnets` output drops straight in.

Every argument and block of the three resources can be set through an input, except the subnet's
`network_security_group_id_wo`, `route_table_id_wo` and their `*_wo_version`, left out on purpose:
they are write-only alternatives to the association resources this module already uses, and exposing
both would give two ways to associate.

**Timeouts:** each subnet entry takes `timeouts` for the subnet and `nsg_association_timeouts` /
`route_table_association_timeouts` for its associations. Every key is optional with no default, so
the provider's own default applies unless you set one.

## Usage

```hcl
module "subnet" {
  source  = "libre-devops/subnet/azurerm"
  version = "~> 5.0"

  virtual_network_id = module.network.vnet_id

  subnets = {
    "snet-app-vnet-ldo-uks-prd-001" = {
      address_prefixes = ["10.0.1.0/24"]
      service_endpoint = [{ service = "Microsoft.Storage" }]
      delegations      = ["Microsoft.Web/serverFarms"]
    }
  }

  nsg_associations = {
    "snet-app-vnet-ldo-uks-prd-001" = module.nsg.id
  }
}
```

## Upgrading from 4.x

This release needs azurerm `>= 5.0.0, < 6.0.0`. azurerm 5 registers no resource providers by
default, so the calling stack's provider block should list what it needs, for example
`resource_providers_to_register = ["Microsoft.Network"]`.

One input changes shape:

| 4.x | 5.x |
|-----|-----|
| `subnets[*].service_endpoints = ["Microsoft.Storage"]` | `subnets[*].service_endpoint = [{ service = "Microsoft.Storage" }]`, following azurerm 5's removal of `service_endpoints` on `azurerm_subnet` |

Terraform would normally drop an object key the type does not declare without an error, so a subnet
still setting `service_endpoints` would quietly plan to remove its endpoints. The module therefore
still declares the old key, only to fail the plan with a message naming `service_endpoint` when it
is set.

Everything else is new and optional: per subnet, `service_endpoint[*].network_identifier`,
`timeouts`, `nsg_association_timeouts` and `route_table_association_timeouts`.

## Examples

- [`examples/minimal`](./examples/minimal) - add one subnet to a vnet.
- [`examples/complete`](./examples/complete) - calculate subnets, then add them with service
  endpoints, a delegation, NSG / route table associations, and timeouts.

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `default_outbound_off` | `azurerm_subnet` | Set `default_outbound_access_enabled` to false, so that machines reach the internet only by a way out you chose, such as a NAT gateway. Ignore this if the subnet holds no machines of your own, such as one delegated to a managed service. |
| `private_endpoint_policies_on` | `azurerm_subnet` | Set `private_endpoint_network_policies` to Enabled, so that network security groups and route tables apply to private endpoints too. Ignore this if the subnet holds no private endpoints, or if they are meant to bypass those rules. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-azure` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just schema-coverage` (every provider argument and block exposed; needs uv), `just plan`,
`just apply`, `just destroy`, `just e2e`, `just test`, `just policy` (the Terraform policies and
their tests; needs tfpolicy), and `just docs` (the plan/apply/destroy recipes mirror the action,
including the storage firewall dance; `just e2e` applies an example then always destroys it,
defaulting to `minimal`, so nothing is left running). Releasing is also `just`:
`just increment-release [patch|minor|major]` bumps, tags, and publishes a GitHub release, and the
Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) (the
machine-applied source of truth, passed to Trivy with `--ignorefile`) and are mirrored in the table
below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| _None_   |          |         |               |

To add an exception: add an entry to `.trivyignore.yaml` (`id`, optional `paths` to scope it, and a
`statement` recording why), then add a matching row here. Where the finding is out of this module's
scope, point the justification at the Libre DevOps module that does address it (for example the
private-endpoint module). Both the file and this table are reviewed in the pull request.

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.
