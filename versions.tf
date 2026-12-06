terraform {
  required_version = ">= 1.8.2"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.46.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = ">= 4.0.5, != 4.2.0, < 5.0.0"
    }
  }
}