resource "azurerm_resource_group" "rg" {
  name     = "azlab-05-terraform"
  location = "australiasoutheast"
}
resource "azurerm_virtual_network" "vnet" {
    name     = "azlab-05-vnet"
    location = azurerm_resource_group.rg.location
    resource_group_name = azurerm_resource_group.rg.name
    address_space = ["10.0.0.0/16"]
}
resource "azurerm_subnet" "func" {
    name = "azlab-05-snet-func"
    resource_group_name = azurerm_resource_group.rg.name
    virtual_network_name = azurerm_virtual_network.vnet.name
    address_prefixes = ["10.0.1.0/24"]
} 
resource "azurerm_subnet" "pe" {
    name = "azlab-05-snet-pe"
    resource_group_name = azurerm_resource_group.rg.name
    virtual_network_name = azurerm_virtual_network.vnet.name
    address_prefixes = ["10.0.0.0/27"]
} 

resource "azurerm_storage_account" "sa" {
    name = "azlab05storage"
    location = azurerm_resource_group.rg.location
    resource_group_name = azurerm_resource_group.rg.name
    account_tier = "Standard"
    account_replication_type = "LRS"
    public_network_access = "Disabled"
    shared_access_key_enabled = false
}

