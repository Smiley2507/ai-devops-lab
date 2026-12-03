# Partial configuration: pass the bucket with -backend-config=backend.hcl (see backend.hcl.example).
terraform {
  backend "s3" {
    key          = "techstream/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}
