locals {
  win_adminuser = "adminuser"
  win_labels = join(",", concat(
    ["azure", "windows", var.project.entity, "${var.project.product}-${var.project.customer}", var.purpose, var.stage],
    var.github_actions_runner.labels,
  ))
  win_ephemeral_flag = var.github_actions_runner.ephemeral ? "--ephemeral" : ""
}

module "vmss-windows" {
  count  = var.vm.os_type == "windows" ? 1 : 0
  source = "../vm-windows"

  providers = {
    azurerm = azurerm
    azapi   = azapi
  }

  base_name = "gha-runner-${var.project.product}-${var.project.customer}-win-${var.purpose}"
  stage     = var.stage
  project   = var.project
  location  = var.location
  network   = var.network

  vm = {
    size = var.vm.size
    admin = {
      username = local.win_adminuser
      password = var.vm.admin_password
    }
    os_disk = {
      size_gb              = var.vm.os_disk.size_gb
      storage_account_type = var.vm.os_disk.storage_account_type
    }
    image = {
      id = "${var.vm.image.id}/versions/${var.vm.image.version}"
    }
    identity = { type = "UserAssigned" }
    bootstrap_command = join(" ", [
      "powershell -ExecutionPolicy Unrestricted -Command",
      "\"$ErrorActionPreference='Stop';",
      "$env:Path += ';C:\\Program Files\\Microsoft SDKs\\Azure\\CLI2\\wbin;C:\\Program Files (x86)\\Microsoft SDKs\\Azure\\CLI2\\wbin';",
      "az login --identity --client-id '__IDENTITY_CLIENT_ID__' --allow-no-subscriptions --output none;",
      "$pat = az keyvault secret show --vault-name '${var.key_vault.name}' --name 'gha-runner-pat' --query value -o tsv;",
      "$tok = (Invoke-RestMethod -Method Post -Uri 'https://api.github.com/repos/${var.github_actions_runner.repo}/actions/runners/registration-token' -Headers @{Authorization=('token ' + $pat); Accept='application/vnd.github+json'}).token;",
      "cd C:\\actions-runner;",
      "if (-not (Test-Path .\\config.cmd)) { Invoke-WebRequest -Uri 'https://github.com/actions/runner/releases/download/v2.321.0/actions-runner-win-x64-2.321.0.zip' -OutFile runner.zip; Expand-Archive runner.zip -DestinationPath . -Force };",
      ".\\config.cmd --unattended --replace --url 'https://github.com/${var.github_actions_runner.repo}' --token $tok --name $env:COMPUTERNAME --labels '${local.win_labels}' ${local.win_ephemeral_flag} --runasservice\""
    ])
  }

  key_vault       = { id = var.key_vault.id }
  role_assignment = var.role_assignment

  vmss = {
    instances               = var.github_actions_runner.static_pool
    ignore_changed_capacity = coalesce(var.ignore_changed_capacity, var.github_actions_runner.ephemeral)
    scale_in = {
      rule           = "OldestVM"
      force_deletion = false
    }
  }
}