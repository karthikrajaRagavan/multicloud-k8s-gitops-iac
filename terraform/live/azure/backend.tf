# State lives in an Azure Storage blob container. Azure locks the state with a blob lease, and
# use_azuread_auth signs in with Entra ID instead of a storage account key. Values are passed at
# init time:
#   terraform init -backend-config=dev.tfbackend
terraform {
  backend "azurerm" {
    use_azuread_auth = true
  }
}
