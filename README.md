# Terraform module for AWS VPC Client VPN endpoint
This terraform module creates all necessary AWS services, certificates, keys, and *.ovpn configurations files.

With this module, you avoid the need to manually generate ca, server, client keys, and certificates, everything is automated. After generating all required keys and certificates, they are stored in AWS ACM and AWS SSM Parameter store.

Also, *.ovpn configurations files for VPN users are created and stored in an S3 bucket ({project-name}-{environment}-vpn-config-files). These *.ovpn configurations files are ready to be used without any customization (adding client certificate and key), you just need to download one of generated *.ovpn files, import it into a VPN client, and connect to the targeted VPC network.

This terraform module is for AWS VPC Client VPN mutual authentication only.

Recomanded VPN clients:

- [AWS Client VPN - Downloads](https://aws.amazon.com/vpn/client-vpn-download//)
- [OpenVPN -Community Downloads](https://openvpn.net/community-downloads/)

### How to add a new user config or remove an existing user config
To add new user config, new value within input variable `aws-vpn-client-list` should be added (example: `aws-vpn-client-list    = ["root", "user-1", "user2", "new-user"]`).

To remove existing user config, value from input variable `aws-vpn-client-list` should be removed (example: `aws-vpn-client-list    = ["root", "user-1"]`). NOTE: Do not delete "root" user!!

### Revoking access of a removed user
Removing a user from `aws-vpn-client-list` deletes that user's certificate, key and *.ovpn file from AWS. A copy of the *.ovpn file that the user already downloaded stays valid, because its certificate is still signed by the VPN CA.

To block removed users, set `enforce_client_list = true`. The module then creates a small Lambda function (client connect handler) with its IAM role and log group, and the VPN endpoint accepts only users that are currently in `aws-vpn-client-list`.

- A removed user is rejected on the next connection attempt. A session that is already open stays open until `session_timeout_hours` expires. To close it immediately, find it with `aws ec2 describe-client-vpn-connections --client-vpn-endpoint-id <endpoint id>` and close it with `aws ec2 terminate-client-vpn-connections --client-vpn-endpoint-id <endpoint id> --connection-id <connection id>`.
- Users are recognised by name, not by certificate. Never use the name of a removed user again, not even for the same person, because the old *.ovpn file would work again. Give a returning user, or a user whose device was lost, a new name (example: `user-1-b`).
- The "root" user is always allowed. Do not hand out its *.ovpn file.
- AWS denies every new connection while the Lambda function cannot be invoked.
- Users of the AWS provided client need version 1.2.6 or later on Windows and 1.2.4 or later on macOS.
- Project name, environment and user names can contain only letters, digits, dot, dash and underscore when `enforce_client_list` is true.
- The module now controls the client connect handler setting of the VPN endpoint. If you attached your own handler to the endpoint outside of this module, it is switched off when you upgrade.


## Usage

```hcl
module "vpn-client" {
  source  = "babicamir/vpn-client/aws"
  version = "{version}"
  organization_name      = "OrganizationName"
  project-name           = "MyProject"
  environment            = "default"
  # Network information
  vpc_id                 = "{VPC id}"
  subnet_id              = "{subnet id}"
  client_cidr_block      = "172.0.0.0/22" # It must be different from the primary VPC CIDR
  # VPN config options
  split_tunnel           = "true" # or false
  vpn_inactive_period = "300" # seconds
  session_timeout_hours  = "8"
  logs_retention_in_days = "7"
  # List of users to be created
  aws-vpn-client-list    = ["root", "user-1", "user2"] #Do not delete "root" user!
  # Optional
  # dns_servers         = ["10.0.0.2"] # DNS servers for VPN clients, for example the VPC resolver (VPC CIDR base + 2)
  # enforce_client_list = true         # Only users from aws-vpn-client-list can connect
}
```
### Creating additional client or user *.ovpn configuration  

To generate additional *.ovpn configuration for new user, you just need add new value in `aws-vpn-client-list    = ["root", "user-1", "new-user????"]` input variable. Make sure to keep the root user as it is used to create aws_ec2_client_vpn_endpoint resource.



## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.8.2 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 5.46.0 |


## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 5.46.0 |
| <a name="provider_tls"></a> [tls](#provider\_tls) | >= 4.0.5, != 4.2.0, < 5.0.0 |


## Inputs
| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| organization_name | Organization name!? | `string` | `[]` | yes |
| project-name | Project name!? | `string` | `[]` | yes |
| environment | Environment name!? | `string` | `[]` | yes |
| tags | Custom, user-defined tags | `map` | `[]` | no |
| aws-vpn-client-list | VPN client list!? | `set(string)` | `[]` | yes |
| vpc_id | VPC ID | `string` | `[]` | yes |
| subnet_id | Subnet for client vpn network association. It is recommended that it be a private subnet. | `string` | `[]` | yes |
| client_cidr_block | AWS VPN client cidr block. It must be different from the primary VPC CIDR | `string` | `[]` | yes |
| split_tunnel | Split tunnel traffic (true or false) | `bool` | `[]` | yes |
| vpn_inactive_period | VPN inactive period in seconds | `number` | `[]` | yes |
| session_timeout_hours | Session timeout hours | `number` | `[]` | yes |
| logs_retention_in_days | VPN client list!? | `number` | `[]` | yes |
| dns_servers | One or two DNS server IPv4 addresses for VPN clients. If it is not set, clients use the DNS servers of their own device and private hosted zones are not resolved. Set the VPC resolver (VPC CIDR base + 2) to resolve them. Changing this value resets active client connections. | `list(string)` | `null` | no |
| enforce_client_list | Only users that are currently in `aws-vpn-client-list` can connect (client connect handler Lambda). See "Revoking access of a removed user". | `bool` | `false` | no |
| connect_handler_runtime | Python Lambda runtime of the client connect handler. Raise it when AWS retires the default runtime. A newer runtime can require a newer AWS provider version. | `string` | `"python3.12"` | no |


## Outputs
| Name | Description |
|------|-------------|
| <a name="aws_ec2_client_vpn_endpoint"></a> [aws_ec2_client_vpn_endpoint](#output\_aws_ec2_client_vpn_endpoint) | All attributes for resource for: aws_ec2_client_vpn_endpoint |
| <a name="aws_vpn_security_group"></a> [aws_vpn_security_group](#output\_aws_vpn_security_group) | All attributes for resource for: aws_vpn_security_group |
 
## Additional info
More info about AWS Client VPN and Terraform you can found on following links:
- [What is AWS Client VPN?](https://docs.aws.amazon.com/vpn/latest/clientvpn-admin/what-is.html)
- [How AWS Client VPN works?](https://docs.aws.amazon.com/vpn/latest/clientvpn-admin/how-it-works.html)
- [Mutual authentication](https://docs.aws.amazon.com/vpn/latest/clientvpn-admin/client-authentication.html#mutual)
- [AWS Client VPN quotas](https://docs.aws.amazon.com/vpn/latest/clientvpn-admin/limits.html)
- [Troubleshooting Client VPN](https://docs.aws.amazon.com/vpn/latest/clientvpn-admin/troubleshooting.html)
- [Terraform Documentation](https://www.terraform.io/docs)


