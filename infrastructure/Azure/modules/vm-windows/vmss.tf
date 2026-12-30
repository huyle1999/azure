locals {
  active_vmss = (
    var.vmss.ignore_changed_capacity
    ? azurerm_windows_virtual_machine_scale_set.vmss_ignore_capacity[0]
    : azurerm_windows_virtual_machine_scale_set.vmss[0]
  )
  # Windows giới hạn computer_name_prefix tối đa 9 ký tự
  win_prefix = "win${substr(replace(var.base_name, "-", ""), 0, 6)}"
}

resource "azurerm_windows_virtual_machine_scale_set" "vmss" {
  count = !var.vmss.ignore_changed_capacity ? 1 : 0
  depends_on = [
    azapi_resource_action.encryption_at_host,
    azurerm_role_assignment.kv_secret_user,
    azurerm_role_assignment.custom,
  ]
  name                       = "vmss_${local.base_name_and_stage}"
  computer_name_prefix       = local.win_prefix
  tags                       = local.tags
  resource_group_name        = azurerm_resource_group.rg.name
  location                   = azurerm_resource_group.rg.location
  sku                        = var.vm.size
  instances                  = var.vmss.instances
  admin_username             = var.vm.admin.username
  admin_password             = var.vm.admin.password
  encryption_at_host_enabled = var.vm.encryption_at_host
  source_image_id            = var.vm.image.id

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = var.vm.os_disk.storage_account_type
    disk_size_gb         = var.vm.os_disk.size_gb
  }

  identity {
    type         = var.vm.identity.type
    identity_ids = var.vm.identity.type == "UserAssigned" ? [azurerm_user_assigned_identity.vmss[0].id] : null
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

  dynamic "extension" {
    for_each = var.vm.bootstrap_command != null ? [1] : []
    content {
      name                 = "BootstrapGhaRunner"
      publisher            = "Microsoft.Compute"
      type                 = "CustomScriptExtension"
      type_handler_version = "1.10"
      settings = jsonencode({
        commandToExecute = replace(
          var.vm.bootstrap_command,
          "__IDENTITY_CLIENT_ID__",
          try(azurerm_user_assigned_identity.vmss[0].client_id, "")
        )
      })
    }
  }
}

resource "azurerm_windows_virtual_machine_scale_set" "vmss_ignore_capacity" {
  count = var.vmss.ignore_changed_capacity ? 1 : 0
  depends_on = [
    azapi_resource_action.encryption_at_host,
    azurerm_role_assignment.kv_secret_user,
    azurerm_role_assignment.custom,
  ]

  lifecycle {
    ignore_changes = [instances]
  }

  name                       = "vmss_${local.base_name_and_stage}"
  computer_name_prefix       = local.win_prefix
  tags                       = local.tags
  resource_group_name        = azurerm_resource_group.rg.name
  location                   = azurerm_resource_group.rg.location
  sku                        = var.vm.size
  instances                  = var.vmss.instances
  admin_username             = var.vm.admin.username
  admin_password             = var.vm.admin.password
  encryption_at_host_enabled = var.vm.encryption_at_host
  source_image_id            = var.vm.image.id

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = var.vm.os_disk.storage_account_type
    disk_size_gb         = var.vm.os_disk.size_gb
  }

  identity {
    type         = var.vm.identity.type
    identity_ids = var.vm.identity.type == "UserAssigned" ? [azurerm_user_assigned_identity.vmss[0].id] : null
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

  dynamic "extension" {
    for_each = var.vm.bootstrap_command != null ? [1] : []
    content {
      name                 = "BootstrapGhaRunner"
      publisher            = "Microsoft.Compute"
      type                 = "CustomScriptExtension"
      type_handler_version = "1.10"
      settings = jsonencode({
        commandToExecute = replace(
          var.vm.bootstrap_command,
          "__IDENTITY_CLIENT_ID__",
          try(azurerm_user_assigned_identity.vmss[0].client_id, "")
        )
      })
    }
  }
}