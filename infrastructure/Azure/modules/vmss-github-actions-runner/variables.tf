variable "project" {
  type = object({
    entity   = optional(string, "xc-ce")
    product  = optional(string)
    customer = optional(string)
  })
}

variable "purpose" {
  type    = string
  default = "default"
}

variable "stage" {
  type = string
  validation {
    condition     = contains(["dev", "qa", "prd"], var.stage)
    error_message = "stage must be one of 'dev', 'qa', or 'prd'."
  }
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "location" {
  type    = string
  default = "eastasia"
}

variable "network" {
  type = any
}

variable "key_vault" {
  type = object({
    id   = string
    name = string
  })
}

variable "role_assignment" {
  type    = list(any)
  default = []
}

variable "vm" {
  type = object({
    size           = optional(string, "Standard_B2s")
    ssh_public_key = optional(string, null)
    admin_password = optional(string, null)
    os_type        = optional(string, "linux") # "linux" hoặc "windows"
    os_disk = object({
      size_gb              = optional(number, 64)
      storage_account_type = optional(string, "Standard_LRS")
    })
    image = object({
      id      = string # ID của azurerm_shared_image
      version = optional(string, "latest")
    })
  })
}

variable "ignore_changed_capacity" {
  type    = bool
  default = null
}

variable "github_actions_runner" {
  type = object({
    static_pool = optional(number, 0)
    repo        = string # Dạng "<USER>/<REPO>" cho GitHub cá nhân
    labels      = optional(list(string), [])
    ephemeral   = optional(bool, false)
  })
}
