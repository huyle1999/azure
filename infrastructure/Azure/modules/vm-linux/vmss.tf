locals {
  active_vmss = (
    var.vmss.ignore_changed_capacity
    ? azurerm_linux_virtual_machine_scale_set.vmss_ignore_capacity[0]
    : azurerm_linux_virtual_machine_scale_set.vmss[0]
  )
}

resource "azurerm_linux_virtual_machine_scale_set" "vmss" {
  count = !var.vmss.ignore_changed_capacity ? 1 : 0
  depends_on = [
    azapi_resource_action.encryption_at_host
  ]
  name                       = "vmss_${local.base_name_and_stage}"
  computer_name_prefix       = "vmssi-${substr(replace(var.base_name, "-", ""), 0, 12)}"
  tags                       = local.tags
  resource_group_name        = azurerm_resource_group.rg.name
  location                   = azurerm_resource_group.rg.location
  sku                        = var.vm.size
  instances                  = var.vmss.instances
  admin_username             = var.vm.admin.username
  encryption_at_host_enabled = var.vm.encryption_at_host
  source_image_id            = var.vm.image.id
  custom_data                = var.vm.cloud_init_yaml != null ? base64encode(var.vm.cloud_init_yaml) : null

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = var.vm.os_disk.storage_account_type
    disk_size_gb         = var.vm.os_disk.size_gb
  }

  admin_ssh_key {
    username   = var.vm.admin.username
    public_key = var.vm.admin.ssh_public_key
  }

  identity {
    type = var.vm.identity.type
  }

  network_interface {
    name    = "nic-vmssi_${local.base_name_and_stage}"
    primary = true
    ip_configuration {
      name      = "internal"
      primary   = true
      subnet_id = try(azurerm_subnet.vm_subnet[0].id, data.azurerm_subnet.existing_subnet[0].id)
    }
  }

  scale_in {
    rule                   = var.vmss.scale_in.rule
    force_deletion_enabled = var.vmss.scale_in.force_deletion
  }
}

# Giống pmt: tách riêng resource có lifecycle ignore_changes = [instances] cho ephemeral runner
resource "azurerm_linux_virtual_machine_scale_set" "vmss_ignore_capacity" {
  count = var.vmss.ignore_changed_capacity ? 1 : 0

  lifecycle {
    ignore_changes = [instances]
  }

  name                       = "vmss_${local.base_name_and_stage}"
  computer_name_prefix       = "vmssi-${substr(replace(var.base_name, "-", ""), 0, 12)}"
  tags                       = local.tags
  resource_group_name        = azurerm_resource_group.rg.name
  location                   = azurerm_resource_group.rg.location
  sku                        = var.vm.size
  instances                  = var.vmss.instances
  admin_username             = var.vm.admin.username
  encryption_at_host_enabled = var.vm.encryption_at_host
  source_image_id            = var.vm.image.id
  custom_data                = var.vm.cloud_init_yaml != null ? base64encode(var.vm.cloud_init_yaml) : null

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = var.vm.os_disk.storage_account_type
    disk_size_gb         = var.vm.os_disk.size_gb
  }

  admin_ssh_key {
    username   = var.vm.admin.username
    public_key = var.vm.admin.ssh_public_key
  }

  identity {
    type = var.vm.identity.type
  }

  network_interface {
    name    = "nic-vmssi_${local.base_name_and_stage}"
    primary = true
    ip_configuration {
      name      = "internal"
      primary   = true
      subnet_id = try(azurerm_subnet.vm_subnet[0].id, data.azurerm_subnet.existing_subnet[0].id)
    }
  }

  scale_in {
    rule                   = var.vmss.scale_in.rule
    force_deletion_enabled = var.vmss.scale_in.force_deletion
  }
}
