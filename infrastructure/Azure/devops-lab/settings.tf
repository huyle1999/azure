locals {
  stage     = yamldecode(file("${path.module}/${terraform.workspace}.yaml"))
  base_name = "ghalab"
  location  = "southeastasia"
}
