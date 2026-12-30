locals {
  stage     = yamldecode(file("${path.module}/${terraform.workspace}.yaml"))
  base_name = "ghalab"
  location  = "eastasia"

  project = {
    entity   = "xc-ce"
    product  = "devops"
    customer = "lab"
  }

  _subnet_standard_size = 64 # 64 IP -> /26 (giống pmt)
  subnets = {
    standard_size = (32 - ceil(log(local._subnet_standard_size, 2)))
    github_actions_runner = {
      # Lưu ý cidrsubnet: snet-runners đã chiếm 10.10.1.0/24 (tương ứng netnum 4..7 của /26)
      # nên ta dùng netnum 8 (10.10.2.0/26) và 9 (10.10.2.64/26) để không bị trùng IP!
      linux_default   = 8
      windows_default = 9
    }
  }

  ssh_public_key = file("${path.module}/ssh-keys/id_rsa_gha_runner.pub")
}
