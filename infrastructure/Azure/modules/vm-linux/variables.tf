variable "base_name" {
  type = string
  validation {
    condition     = strcontains(var.base_name, "_") == false
    error_message = "base_name cannot contain underscores ('_')."
  }
}

variable "stage" {
  type = string
  validation {
    condition     = contains(["dev", "qa", "prd"], var.stage)
    error_message = "stage must be one of 'dev', 'qa', or 'prd'."
  }
}

variable "project" {
  type = object({
    entity   = optional(string, "xc-ce")
    product  = optional(string)
    customer = optional(string)
  })
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "location" {
  type    = string
  default = "eastasia"
}

variable "resource_group_name" {
  type    = string
  default = null
}

variable "network" {
  type = object({
    resource_group_name = string
    vnet = object({
      name          = string
      address_space = optional(string)
    })
    subnet = object({
      create = optional(bool, false)
      name   = optional(string)
      size   = optional(number)
      netnum = optional(number)
    })
  })
}

variable "key_vault" {
  type    = object({ id = string })
  default = { id = "" }
}

variable "role_assignment" {
  type = list(object({
    scope_id             = string
    role_definition_name = string
  }))
  default = []
}

variable "vm" {
  type = object({
    size               = string
    encryption_at_host = optional(bool, false)
    admin = object({
      username       = optional(string, "adminuser")
      ssh_public_key = string
    })
    os_disk = object({
      size_gb              = optional(number, 64)
      storage_account_type = optional(string, "Standard_LRS")
    })
    image = object({
      id = string
    })
    identity = optional(object({
      type = optional(string, "SystemAssigned")
    }), { type = "SystemAssigned" })
    cloud_init_yaml = optional(string, null)
  })
}

variable "vmss" {
  type = object({
    instances               = number
    ignore_changed_capacity = optional(bool, false)
    scale_in = optional(object({
      rule           = optional(string, "OldestVM")
      force_deletion = optional(bool, false)
    }), { rule = "OldestVM", force_deletion = false })
  })
}
