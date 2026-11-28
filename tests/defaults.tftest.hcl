# Plan-time tests for the module. The azurerm provider is mocked, so no credentials, no
# features block, and no cloud calls are needed:
#   terraform init -backend=false && terraform test

mock_provider "azurerm" {}

variables {
  virtual_network_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-ldo-uks-tst-001/providers/Microsoft.Network/virtualNetworks/vnet-ldo-uks-tst-001"
  subnets = {
    "snet-app-vnet-ldo-uks-tst-001" = {
      address_prefixes = ["10.0.1.0/24"]
    }
  }
}

run "creates_subnet_in_the_parsed_vnet" {
  command = plan

  assert {
    condition     = length(azurerm_subnet.this) == length(var.subnets)
    error_message = "One subnet should be created per entry."
  }

  assert {
    condition     = output.resource_group_name == "rg-ldo-uks-tst-001" && output.virtual_network_name == "vnet-ldo-uks-tst-001"
    error_message = "The resource group and virtual network names should be parsed from virtual_network_id."
  }
}

run "subnet_secure_defaults" {
  command = plan

  assert {
    condition     = azurerm_subnet.this["snet-app-vnet-ldo-uks-tst-001"].private_endpoint_network_policies == "Enabled" && azurerm_subnet.this["snet-app-vnet-ldo-uks-tst-001"].default_outbound_access_enabled == false
    error_message = "Secure subnet defaults should match the network module (Enabled, false)."
  }
}

run "associations_created_from_maps" {
  command = plan

  variables {
    nsg_associations = {
      "snet-app-vnet-ldo-uks-tst-001" = "/subscriptions/0000/resourceGroups/rg/providers/Microsoft.Network/networkSecurityGroups/nsg-app"
    }
    route_table_associations = {
      "snet-app-vnet-ldo-uks-tst-001" = "/subscriptions/0000/resourceGroups/rg/providers/Microsoft.Network/routeTables/rt-app"
    }
  }

  assert {
    condition     = length(azurerm_subnet_network_security_group_association.this) == 1 && length(azurerm_subnet_route_table_association.this) == 1
    error_message = "Associations should be created from the association maps."
  }
}

run "exposes_subnet_ids_zipmap" {
  command = plan

  assert {
    condition     = output.subnet_ids_zipmap["snet-app-vnet-ldo-uks-tst-001"].name == "snet-app-vnet-ldo-uks-tst-001"
    error_message = "subnet_ids_zipmap should map each subnet name to a { name, id } object."
  }
}

run "rejects_a_non_vnet_id" {
  command = plan

  variables {
    virtual_network_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Storage/storageAccounts/sa"
  }

  expect_failures = [var.virtual_network_id]
}

run "rejects_invalid_private_endpoint_network_policies" {
  command = plan

  variables {
    subnets = {
      "snet-bad" = {
        address_prefixes                  = ["10.0.1.0/24"]
        private_endpoint_network_policies = "Sometimes"
      }
    }
  }

  expect_failures = [var.subnets]
}

# azurerm 5 replaced the subnet's service_endpoints list with service_endpoint blocks; the module's
# input follows it, so each entry must reach the resource as a block.
run "service_endpoint_blocks_reach_subnet" {
  command = plan

  variables {
    subnets = {
      "snet-app-vnet-ldo-uks-tst-001" = {
        address_prefixes = ["10.0.1.0/24"]
        service_endpoint = [
          { service = "Microsoft.Storage", network_identifier = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/networkSecurityPerimeters/nsp" },
          { service = "Microsoft.KeyVault" },
        ]
      }
    }
  }

  assert {
    condition     = length(azurerm_subnet.this["snet-app-vnet-ldo-uks-tst-001"].service_endpoint) == 2
    error_message = "Each service_endpoint entry should become a service_endpoint block."
  }

  assert {
    condition     = azurerm_subnet.this["snet-app-vnet-ldo-uks-tst-001"].service_endpoint[0].service == "Microsoft.Storage"
    error_message = "service_endpoint[*].service should reach the subnet."
  }

  assert {
    condition     = azurerm_subnet.this["snet-app-vnet-ldo-uks-tst-001"].service_endpoint[0].network_identifier == "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg/providers/Microsoft.Network/networkSecurityPerimeters/nsp"
    error_message = "service_endpoint[*].network_identifier should reach the subnet."
  }

  assert {
    condition     = azurerm_subnet.this["snet-app-vnet-ldo-uks-tst-001"].service_endpoint[1].network_identifier == null
    error_message = "network_identifier should stay unset when not given."
  }
}

run "no_service_endpoints_by_default" {
  command = plan

  assert {
    condition     = length(azurerm_subnet.this["snet-app-vnet-ldo-uks-tst-001"].service_endpoint) == 0
    error_message = "A subnet should have no service_endpoint blocks unless asked."
  }
}

run "rejects_unknown_service_endpoint" {
  command = plan

  variables {
    subnets = {
      "snet-app-vnet-ldo-uks-tst-001" = {
        address_prefixes = ["10.0.1.0/24"]
        service_endpoint = [{ service = "Microsoft.Nonsense" }]
      }
    }
  }

  expect_failures = [var.subnets]
}

run "rejects_the_4x_service_endpoints_key" {
  command = plan

  variables {
    subnets = {
      "snet-app" = {
        address_prefixes  = ["10.0.1.0/24"]
        service_endpoints = ["Microsoft.Storage"]
      }
    }
  }

  expect_failures = [var.subnets]
}

run "timeouts_reach_resources" {
  command = plan

  variables {
    subnets = {
      "snet-app-vnet-ldo-uks-tst-001" = {
        address_prefixes                 = ["10.0.1.0/24"]
        timeouts                         = { create = "45m", update = "20m" }
        nsg_association_timeouts         = { create = "15m" }
        route_table_association_timeouts = { delete = "25m" }
      }
    }
    nsg_associations = {
      "snet-app-vnet-ldo-uks-tst-001" = "/subscriptions/0000/resourceGroups/rg/providers/Microsoft.Network/networkSecurityGroups/nsg-app"
    }
    route_table_associations = {
      "snet-app-vnet-ldo-uks-tst-001" = "/subscriptions/0000/resourceGroups/rg/providers/Microsoft.Network/routeTables/rt-app"
    }
  }

  assert {
    condition     = azurerm_subnet.this["snet-app-vnet-ldo-uks-tst-001"].timeouts.create == "45m" && azurerm_subnet.this["snet-app-vnet-ldo-uks-tst-001"].timeouts.update == "20m"
    error_message = "A subnet's timeouts should reach the subnet."
  }

  assert {
    condition     = azurerm_subnet.this["snet-app-vnet-ldo-uks-tst-001"].timeouts.read == null && azurerm_subnet.this["snet-app-vnet-ldo-uks-tst-001"].timeouts.delete == null
    error_message = "Timeouts the caller leaves out should stay unset, so the provider's defaults apply."
  }

  assert {
    condition     = azurerm_subnet_network_security_group_association.this["snet-app-vnet-ldo-uks-tst-001"].timeouts.create == "15m"
    error_message = "nsg_association_timeouts should reach the NSG association."
  }

  assert {
    condition     = azurerm_subnet_route_table_association.this["snet-app-vnet-ldo-uks-tst-001"].timeouts.delete == "25m"
    error_message = "route_table_association_timeouts should reach the route table association."
  }
}

run "timeouts_unset_by_default" {
  command = plan

  variables {
    nsg_associations = {
      "snet-app-vnet-ldo-uks-tst-001" = "/subscriptions/0000/resourceGroups/rg/providers/Microsoft.Network/networkSecurityGroups/nsg-app"
    }
  }

  assert {
    condition     = azurerm_subnet.this["snet-app-vnet-ldo-uks-tst-001"].timeouts.create == null && azurerm_subnet_network_security_group_association.this["snet-app-vnet-ldo-uks-tst-001"].timeouts.create == null
    error_message = "No timeout should be set unless the caller sets one."
  }
}
