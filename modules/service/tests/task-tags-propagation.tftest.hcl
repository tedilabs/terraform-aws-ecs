mock_provider "aws" {
  mock_data "aws_subnet" {
    defaults = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-east-1a" }
  }
}

mock_provider "telemetry" {}

variables {
  name            = "task-tags-propagation-test"
  region          = "us-east-1"
  telemetry       = { enabled = false }
  resource_group  = { enabled = false }
  cluster         = "example"
  runtime         = { launch_type = "FARGATE" }
  task_definition = "arn:aws:ecs:us-east-1:123456789012:task-definition/example:1"
}

run "defaults" {
  command = plan

  assert {
    condition = (
      aws_ecs_service.this.propagate_tags == "NONE" &&
      aws_ecs_service.this.enable_ecs_managed_tags == true
    )
    error_message = "The service must not propagate tags and must enable ECS managed tags by default."
  }
}

run "custom" {
  command = plan

  variables {
    task_tags_propagation = {
      source                   = "SERVICE"
      ecs_managed_tags_enabled = false
    }
  }

  assert {
    condition = (
      aws_ecs_service.this.propagate_tags == "SERVICE" &&
      aws_ecs_service.this.enable_ecs_managed_tags == false
    )
    error_message = "The service must use the configured tags propagation."
  }
}
