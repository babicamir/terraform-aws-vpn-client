variable "organization_name" {
  description = "Organization name!?"
  type        = string
}
variable "project-name" {
  description = "Project name!?"
  type        = string
}
variable "environment" {
  description = "Environment name!?"
  type        = string
}

variable "tags" {
  description = "Custom, user-defined tags"
  type        = map(any)
  default = {
    Terraform   = "true",
    Environment = "production",
  }
}

variable "aws-vpn-client-list" {
  description = "VPN client list!?"
  type        = list(string)
}
variable "vpc_id" {
  description = "VPC ID"
  type        = string
}
variable "subnet_id" {
  description = "Subnet for client vpn network association"
  type        = string
}
variable "client_cidr_block" {
  description = "AWS VPN client cidr block"
  type        = string
}
variable "split_tunnel" {
  description = "Split tunnel traffic"
  type        = bool
}
variable "vpn_inactive_period" {
  description = "VPN inactive period in seconds"
  type        = number
}
variable "session_timeout_hours" {
  description = "Session timeout hours"
  type        = number
}
variable "logs_retention_in_days" {
  description = "VPN client list!?"
  type        = number
}
variable "dns_servers" {
  description = "One or two DNS server IPv4 addresses pushed to VPN clients. When null, clients keep using the DNS servers of their own device, so private hosted zones do not resolve; set the VPC resolver (VPC CIDR base + 2) to resolve them. Changing this resets active client connections."
  type        = list(string)
  default     = null
  validation {
    condition     = var.dns_servers == null || try(length(var.dns_servers) >= 1 && length(var.dns_servers) <= 2 && alltrue([for ip in var.dns_servers : can(cidrnetmask("${ip}/32"))]), false)
    error_message = "dns_servers must be null or a list of one or two IPv4 addresses."
  }
}
variable "enforce_client_list" {
  description = "When true, a client connect handler (Lambda) allows only clients that are currently in aws-vpn-client-list, so removing a name revokes that client on its next connection."
  type        = bool
  default     = false
  nullable    = false
}
variable "connect_handler_runtime" {
  description = "Python Lambda runtime of the client connect handler. Raise it when AWS retires the default runtime. A newer runtime can require a newer AWS provider version."
  type        = string
  default     = "python3.12"
  validation {
    condition     = can(regex("^python3\\.(1[2-9]|[2-9][0-9])$", var.connect_handler_runtime))
    error_message = "connect_handler_runtime must be a Python runtime, python3.12 or newer."
  }
}