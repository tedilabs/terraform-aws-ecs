locals {
  # Predefined metric types of target tracking scaling policies for ECS services.
  # https://docs.aws.amazon.com/autoscaling/application/APIReference/API_PredefinedMetricSpecification.html
  auto_scaling_target_tracking_metrics = {
    "CPU"                    = "ECSServiceAverageCPUUtilization"
    "CPU_HIGH_RESOLUTION"    = "ECSServiceAverageCPUUtilizationHighResolution"
    "MEMORY"                 = "ECSServiceAverageMemoryUtilization"
    "MEMORY_HIGH_RESOLUTION" = "ECSServiceAverageMemoryUtilizationHighResolution"
    "ALB_REQUEST_COUNT"      = "ALBRequestCountPerTarget"
  }

  # Predefined metric pair types of predictive scaling policies for ECS services.
  # https://docs.aws.amazon.com/autoscaling/application/APIReference/API_PredictiveScalingPredefinedMetricPairSpecification.html
  auto_scaling_predictive_metrics = {
    "CPU"               = "ECSServiceCPUUtilization"
    "MEMORY"            = "ECSServiceMemoryUtilization"
    "ALB_REQUEST_COUNT" = "ALBRequestCount"
  }
}


###################################################
# Auto Scaling
###################################################

module "auto_scaling" {
  source  = "tedilabs/misc/aws//modules/scalable-target"
  version = "~> 0.14.0"

  count = var.auto_scaling.enabled ? 1 : 0

  region = var.region

  name = var.name

  service_namespace  = "ecs"
  resource_id        = "service/${var.cluster}/${aws_ecs_service.this.name}"
  scalable_dimension = "ecs:service:DesiredCount"

  min_capacity = var.auto_scaling.min_count
  max_capacity = var.auto_scaling.max_count

  suspension = var.auto_scaling.suspension

  target_tracking_policies = [
    for policy in var.auto_scaling.target_tracking_policies : {
      name         = policy.name
      target_value = policy.target_value
      predefined_metric = {
        type           = local.auto_scaling_target_tracking_metrics[policy.metric]
        resource_label = policy.metric == "ALB_REQUEST_COUNT" ? policy.alb_resource_label : null
      }
      scale_in = {
        enabled         = !policy.disable_scale_in
        cooldown_period = policy.scale_in_cooldown
      }
      scale_out = {
        cooldown_period = policy.scale_out_cooldown
      }
    }
  ]
  step_scaling_policies = [
    for policy in var.auto_scaling.step_scaling_policies : {
      name                     = policy.name
      adjustment_type          = policy.adjustment_type
      steps                    = policy.steps
      cooldown_period          = policy.cooldown
      metric_aggregation_type  = policy.metric_aggregation_type
      min_adjustment_magnitude = policy.min_adjustment_magnitude
    }
  ]
  predictive_scaling_policies = [
    for policy in var.auto_scaling.predictive_scaling_policies : {
      name = policy.name
      metrics = [
        for metric in policy.metrics : {
          target_value = metric.target_value
          predefined_metric_pair = {
            type           = local.auto_scaling_predictive_metrics[metric.metric]
            resource_label = metric.metric == "ALB_REQUEST_COUNT" ? metric.alb_resource_label : null
          }
        }
      ]
      mode                         = policy.mode
      scheduling_buffer_time       = policy.scheduling_buffer_time
      max_capacity_breach_behavior = policy.max_capacity_breach_behavior
      max_capacity_buffer          = policy.max_capacity_buffer
    }
  ]
  scheduled_actions = [
    for action in var.auto_scaling.scheduled_actions : {
      name         = action.name
      schedule     = action.schedule
      timezone     = action.timezone
      start_time   = action.start_time
      end_time     = action.end_time
      min_capacity = action.min_count
      max_capacity = action.max_count
    }
  ]

  resource_group = {
    enabled = false
  }
  module_tags_enabled = false

  tags = merge(
    local.module_tags,
    var.tags,
  )

  telemetry = {
    enabled = false
  }
}
