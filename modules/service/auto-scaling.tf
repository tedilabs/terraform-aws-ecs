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

  min_capacity = var.auto_scaling.min_capacity
  max_capacity = var.auto_scaling.max_capacity

  suspension = var.auto_scaling.suspension

  target_tracking_policies = [
    for policy in var.auto_scaling.target_tracking_policies : {
      name         = policy.name
      target_value = policy.target_value
      predefined_metric = (policy.metric != null
        ? {
          type           = policy.metric
          resource_label = policy.metric == "ALBRequestCountPerTarget" ? policy.alb_resource_label : null
        }
        : null
      )
      custom_metric              = policy.custom_metric
      custom_metric_data_queries = policy.custom_metric_data_queries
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
      name         = policy.name
      target_value = policy.target_value
      predefined_metric_pair = (policy.metric != null
        ? {
          type           = policy.metric
          resource_label = policy.metric == "ALBRequestCount" ? policy.alb_resource_label : null
        }
        : null
      )
      predefined_load_metric = (policy.load_metric != null
        ? {
          type           = policy.load_metric
          resource_label = policy.load_metric == "TotalALBRequestCount" ? policy.alb_resource_label : null
        }
        : null
      )
      predefined_scaling_metric = (policy.scaling_metric != null
        ? {
          type           = policy.scaling_metric
          resource_label = policy.scaling_metric == "ALBRequestCountPerTarget" ? policy.alb_resource_label : null
        }
        : null
      )
      custom_load_metric_data_queries     = policy.custom_load_metric_data_queries
      custom_scaling_metric_data_queries  = policy.custom_scaling_metric_data_queries
      custom_capacity_metric_data_queries = policy.custom_capacity_metric_data_queries
      mode                                = policy.mode
      scheduling_buffer_time              = policy.scheduling_buffer_time
      max_capacity_breach_behavior        = policy.max_capacity_breach_behavior
      max_capacity_buffer                 = policy.max_capacity_buffer
    }
  ]
  scheduled_actions = [
    for action in var.auto_scaling.scheduled_actions : {
      name         = action.name
      schedule     = action.schedule
      timezone     = action.timezone
      start_time   = action.start_time
      end_time     = action.end_time
      min_capacity = action.min_capacity
      max_capacity = action.max_capacity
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
