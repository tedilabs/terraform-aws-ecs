mock_provider "aws" {
  mock_data "aws_subnet" {
    defaults = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-east-1a" }
  }
}

mock_provider "telemetry" {}

variables {
  name                  = "arn-test"
  region                = "us-east-1"
  telemetry             = { enabled = false }
  resource_group        = { enabled = false }
  cluster               = "example"
  runtime               = { launch_type = "FARGATE" }
  task_definition       = "arn:aws:ecs:us-east-1:123456789012:task-definition/example:1"
  task_tags_propagation = {}
}

run "cluster_name" {
  command = plan
}

run "commercial_arn" {
  command = plan

  variables {
    cluster = "arn:aws:ecs:us-east-1:123456789012:cluster/example"
  }

  expect_failures = [var.cluster]
}

run "govcloud_arn" {
  command = plan

  variables {
    cluster = "arn:aws-us-gov:ecs:us-gov-west-1:123456789012:cluster/example"
  }

  expect_failures = [var.cluster]
}

run "china_arn" {
  command = plan

  variables {
    cluster = "arn:aws-cn:ecs:cn-north-1:123456789012:cluster/example"
  }

  expect_failures = [var.cluster]
}
