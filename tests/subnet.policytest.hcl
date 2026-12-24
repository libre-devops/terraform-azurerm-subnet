policytest {
  targets = ["subnet.policy.hcl"]
}

# What the module builds when only the required inputs are given.
resource "azurerm_subnet" "module_defaults" {
  attrs = {
    default_outbound_access_enabled   = false
    private_endpoint_network_policies = "Enabled"
  }
}

resource "azurerm_subnet" "default_outbound_on" {
  expect_failure = true
  attrs = {
    default_outbound_access_enabled   = true
    private_endpoint_network_policies = "Enabled"
  }
}

# What the provider sends when private_endpoint_network_policies is left out.
resource "azurerm_subnet" "private_endpoint_policies_off" {
  expect_failure = true
  attrs = {
    default_outbound_access_enabled   = false
    private_endpoint_network_policies = "Disabled"
  }
}

# Route tables apply to private endpoints, but network security groups do not.
resource "azurerm_subnet" "route_tables_only" {
  expect_failure = true
  attrs = {
    default_outbound_access_enabled   = false
    private_endpoint_network_policies = "RouteTableEnabled"
  }
}

# Network security groups apply to private endpoints, but route tables do not.
resource "azurerm_subnet" "security_groups_only" {
  expect_failure = true
  attrs = {
    default_outbound_access_enabled   = false
    private_endpoint_network_policies = "NetworkSecurityGroupEnabled"
  }
}
