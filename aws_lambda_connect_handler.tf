# Client connect handler (optional): only clients that are currently listed in
# var.aws-vpn-client-list may connect. Removing a name revokes that client.
locals {
  # The function name must start with "AWSClientVPN-". The hash keeps names of different project/environment pairs apart.
  connect_handler_name = "AWSClientVPN-${substr(replace("${var.project-name}-${var.environment}", "/[^a-zA-Z0-9_-]/", "-"), 0, 36)}-${substr(sha256("${var.project-name}/${var.environment}"), 0, 6)}"
  connect_handler_zip  = "${path.module}/lambda/connect_handler.zip"
  allowed_clients_json = jsonencode(sort(distinct(var.aws-vpn-client-list)))
  connect_handler_environment = {
    CN_PREFIX       = local.client_cn_prefix
    CN_SUFFIX       = local.client_cn_suffix
    ALLOWED_CLIENTS = local.allowed_clients_json
  }
}

data "aws_iam_policy_document" "connect_handler_assume" {
  count = var.enforce_client_list ? 1 : 0
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}
resource "aws_iam_role" "connect_handler" {
  count              = var.enforce_client_list ? 1 : 0
  name_prefix        = "AWSClientVPN-connect-"
  assume_role_policy = data.aws_iam_policy_document.connect_handler_assume[0].json
  tags               = var.tags
}
resource "aws_cloudwatch_log_group" "connect_handler" {
  count             = var.enforce_client_list ? 1 : 0
  name              = "/aws/lambda/${local.connect_handler_name}"
  retention_in_days = var.logs_retention_in_days
  tags              = var.tags
}
data "aws_iam_policy_document" "connect_handler_logs" {
  count = var.enforce_client_list ? 1 : 0
  statement {
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.connect_handler[0].arn}:*"]
  }
}
resource "aws_iam_role_policy" "connect_handler_logs" {
  count  = var.enforce_client_list ? 1 : 0
  name   = "write-logs"
  role   = aws_iam_role.connect_handler[0].id
  policy = data.aws_iam_policy_document.connect_handler_logs[0].json
}
resource "aws_lambda_function" "connect_handler" {
  count            = var.enforce_client_list ? 1 : 0
  function_name    = local.connect_handler_name
  description      = "Allows only current VPN clients of ${var.project-name}-${var.environment} to connect"
  role             = aws_iam_role.connect_handler[0].arn
  runtime          = var.connect_handler_runtime
  handler          = "index.handler"
  filename         = local.connect_handler_zip
  source_code_hash = filebase64sha256(local.connect_handler_zip)
  timeout          = 10
  memory_size      = 128
  environment {
    variables = local.connect_handler_environment
  }
  tags = var.tags
  lifecycle {
    # Client VPN denies every connection while its handler points to a missing function,
    # so the function must outlive the endpoint update that stops using it.
    create_before_destroy = true
    precondition {
      condition     = alltrue([for name in concat([var.project-name, var.environment], var.aws-vpn-client-list) : can(regex("^[A-Za-z0-9_.-]+$", name))])
      error_message = "enforce_client_list requires project-name, environment and every client name to contain only letters, digits, dot, dash and underscore."
    }
    precondition {
      # Lambda limits all environment variables together to 4 KB, measured as one JSON document.
      condition     = length(jsonencode(local.connect_handler_environment)) <= 4000
      error_message = "The client list is too large for the connect handler (Lambda environment variables are limited to 4 KB). Shorten the client names or set enforce_client_list = false."
    }
  }
  depends_on = [
    aws_iam_role_policy.connect_handler_logs,
    aws_cloudwatch_log_group.connect_handler,
  ]
}
