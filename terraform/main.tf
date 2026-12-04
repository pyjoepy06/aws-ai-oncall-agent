terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
      version = "~> 6.0"
    }
    archive = {
      source = "hashicorp/archive"
      version = "~> 2.0"
    }
  }
}
provider "aws" {
  region = "us-east-1"
}
variable "notification_email" {
  type = string
}
resource "aws_secretsmanager_secret" "twilio" {
  name = "oncall-agent/twilio-auth-token"
}
resource "aws_sns_topic" "alerts" {
  name = "oncall-agent-alerts"
}
resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol = "email"
  endpoint = var.notification_email
}
resource "aws_iam_role" "lambda" {
  name = "oncall-agent-lambda"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{Effect = "Allow", Action = "sts:AssumeRole", Principal = {Service = "lambda.amazonaws.com"}}]
  })
}
resource "aws_iam_role_policy_attachment" "logs" {
  role = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}
resource "aws_iam_role_policy" "access" {
  role = aws_iam_role.lambda.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {Effect = "Allow", Action = "secretsmanager:GetSecretValue", Resource = aws_secretsmanager_secret.twilio.arn},
      {Effect = "Allow", Action = "sns:Publish", Resource = aws_sns_topic.alerts.arn}
    ]
  })
}
data "archive_file" "lambda" {
  type = "zip"
  source_dir = "${path.module}/../build"
  output_path = "${path.module}/lambda.zip"
}
resource "aws_apigatewayv2_api" "voice" {
  name = "oncall-agent"
  protocol_type = "HTTP"
}
resource "aws_lambda_function" "voice" {
  function_name = "oncall-agent"
  role = aws_iam_role.lambda.arn
  runtime = "python3.12"
  handler = "handler.handler"
  filename = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256
  timeout = 10
  environment {
    variables = {
      SECRET_ARN = aws_secretsmanager_secret.twilio.arn
      TOPIC_ARN = aws_sns_topic.alerts.arn
      VOICE_URL = "${aws_apigatewayv2_api.voice.api_endpoint}/voice/incoming"
    }
  }
}
resource "aws_apigatewayv2_integration" "voice" {
  api_id = aws_apigatewayv2_api.voice.id
  integration_type = "AWS_PROXY"
  integration_uri = aws_lambda_function.voice.invoke_arn
  payload_format_version = "2.0"
}
resource "aws_apigatewayv2_route" "voice" {
  api_id = aws_apigatewayv2_api.voice.id
  route_key = "POST /voice/incoming"
  target = "integrations/${aws_apigatewayv2_integration.voice.id}"
}
resource "aws_apigatewayv2_stage" "default" {
  api_id = aws_apigatewayv2_api.voice.id
  name = "$default"
  auto_deploy = true
}
resource "aws_lambda_permission" "api" {
  statement_id = "AllowApiGateway"
  action = "lambda:InvokeFunction"
  function_name = aws_lambda_function.voice.function_name
  principal = "apigateway.amazonaws.com"
  source_arn = "${aws_apigatewayv2_api.voice.execution_arn}/*/POST/voice/incoming"
}
output "voice_url" {
  value = "${aws_apigatewayv2_api.voice.api_endpoint}/voice/incoming"
}
