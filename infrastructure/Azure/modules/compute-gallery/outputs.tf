output "cg" {
  value = {
    id       = azurerm_shared_image_gallery.cg.id
    name     = azurerm_shared_image_gallery.cg.name
    location = azurerm_shared_image_gallery.cg.location
  }
}
