# The secure defaults of this module's subnets. In an HCP Terraform or Terraform Enterprise policy set they
# check every azurerm_subnet in a plan, whichever module or resource block it comes from. Subnets written
# inside an azurerm_virtual_network are not checked.
policy {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.0.0, < 6.0.0"
    }
  }
}

resource_policy "azurerm_subnet" "default_outbound_off" {
  enforcement_level = "advisory"

  enforce {
    condition     = attrs.default_outbound_access_enabled == false
    error_message = "Set default_outbound_access_enabled to false, so that machines reach the internet only by a way out you chose, such as a NAT gateway. Ignore this if the subnet holds no machines of your own, such as one delegated to a managed service."
  }
}

resource_policy "azurerm_subnet" "private_endpoint_policies_on" {
  enforcement_level = "advisory"

  enforce {
    condition     = attrs.private_endpoint_network_policies == "Enabled"
    error_message = "Set private_endpoint_network_policies to Enabled, so that network security groups and route tables apply to private endpoints too. Ignore this if the subnet holds no private endpoints, or if they are meant to bypass those rules."
  }
}
