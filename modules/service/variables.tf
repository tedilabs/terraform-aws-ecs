variable "region" {
  description = "(Optional) The region in which to create the module resources. If not provided, the module resources will be created in the provider's configured region."
  type        = string
  default     = null
  nullable    = true
}

variable "name" {
  description = "(Required) Desired name for the ECS service."
  type        = string
  nullable    = false
}

variable "cluster" {
  description = "(Required) A name of the ECS cluster to create the service in."
  type        = string
  nullable    = false

  validation {
    condition     = !can(provider::aws::arn_parse(var.cluster))
    error_message = "`cluster` should be a name of the ECS cluster, not ARN. Please provide the cluster name only."
  }
}

variable "task_definition" {
  description = "(Required) The family and revision (`family:revision`) or full ARN of the task definition to run in the service."
  type        = string
  nullable    = false
}

variable "task_tags_propagation" {
  description = <<EOF
  (Optional) A configuration of the tags propagation for the tasks within the service. `task_tags_propagation` as defined below.
    (Optional) `source` - The source of the tags to propagate. Valid values are `NONE`, `SERVICE`, `TASK_DEFINITION`. Defaults to `NONE`.
      `NONE` - Do not propagate any tags.
      `SERVICE` - Propagate the tags from the service.
      `TASK_DEFINITION` - Propagate the tags from the task definition.
    (Optional) `ecs_managed_tags_enabled` - Whether to enable Amazon ECS managed tags for the tasks within the service. Defaults to `true`.
  EOF
  type = object({
    source                   = optional(string, "NONE")
    ecs_managed_tags_enabled = optional(bool, true)
  })
  default  = {}
  nullable = false

  validation {
    condition     = contains(["NONE", "SERVICE", "TASK_DEFINITION"], var.task_tags_propagation.source)
    error_message = "Valid values for `task_tags_propagation.source` are `NONE`, `SERVICE`, `TASK_DEFINITION`."
  }
}

variable "runtime" {
  description = <<EOF
  (Required) A configuration for the runtime platform of the service. `runtime` as defined below.
    (Required) `launch_type` - A launch type on which to run the service. Valid values are `EC2`, `FARGATE`, `EXTERNAL`, `MANAGED_INSTANCES`, `CAPACITY_PROVIDER_STRATEGY`.
      `EC2` — Run tasks on self-managed EC2 instances registered to the cluster.
      `FARGATE` — Run tasks on Fargate On-Demand infrastructure. Fargate Spot infrastructure is available for use but a capacity provider strategy must be used.
      `EXTERNAL` — Run tasks on on-premises or non-AWS infrastructure registered via ECS Anywhere.
      `MANAGED_INSTANCES` — Run tasks on AWS-managed EC2 instances that combine Fargate's operational simplicity with EC2's flexibility (e.g., GPU, specific instance types).
      `CAPACITY_PROVIDER_STRATEGY` - Run tasks using a capacity provider strategy.
    (Optional) `fargate` - A configuration for Fargate-specific runtime options. `fargate` as defined below. Only applicable if `launch_type` is `FARGATE`.
      (Optional) `platform_version` - The platform version on which to run the service. Valid values are `LATEST`, `x.y.z` like `1.4.0`. Defaults to `LATEST`.
    (Optional) `capacity_provider_strategy` - A map of capacity provider strategies for the service. Each key of the map is the name of a capacity provider, and the value is an object that defines the strategy to use for that capacity provider. Each value of `capacity_provider_strategy` as defined below. Only applicable if `launch_type` is `CAPACITY_PROVIDER_STRATEGY`.
      (Optional) `weight` - The relative percentage of the total number of tasks launched that should use the capacity provider. The weight value is taken into consideration after the base value, if defined, is satisfied.  If no weight value is specified, the default value of 0 is used. When multiple capacity providers are specified within a capacity provider strategy, at least one of the capacity providers must have a weight value greater than zero and any capacity providers with a weight of 0 can't be used to place tasks. If you specify multiple capacity providers in a strategy that all have a weight of 0 , any RunTask or CreateService actions using the capacity provider strategy will fail. Defaults to `0`.
      (Optional) `base` - The number of tasks, at a minimum, to run on the specified capacity provider. Only one capacity provider in a strategy can have a base defined. Defaults to `0`.
  EOF
  type = object({
    launch_type = string
    fargate = optional(object({
      platform_version = optional(string, "LATEST")
    }), {})
    capacity_provider_strategy = optional(map(object({
      weight = optional(number, 0)
      base   = optional(number, 0)
    })), {})
  })
  nullable = false

  validation {
    condition     = contains(["EC2", "FARGATE", "EXTERNAL", "MANAGED_INSTANCES", "CAPACITY_PROVIDER_STRATEGY"], var.runtime.launch_type)
    error_message = "Valid values for `runtime.launch_type` are `EC2`, `FARGATE`, `EXTERNAL`, `MANAGED_INSTANCES`, `CAPACITY_PROVIDER_STRATEGY`."
  }
  validation {
    condition = (
      var.runtime.fargate.platform_version == "LATEST" ||
      regex("^\\d+\\.\\d+\\.\\d+$", var.runtime.fargate.platform_version) != null
    )
    error_message = "`runtime.fargate.platform_version` must be `LATEST` or in `x.y.z` format like `1.4.0`."
  }
}

variable "placement_constraints" {
  description = <<EOF
  (Optional) A list of placement constraints for the service. You can use constraints to place tasks based on member attributes. Maximum number of `placement_constraints` is `10`. Each item of `placement_constraints` as defined below.
    (Required) `type` - The type of constraint. Valid values are `distinctInstance`, `memberOf`.
    (Optional) `expression` - The cluster query language expression to apply to the constraint. Only required when `type` is `memberOf`.
  EOF
  type = list(object({
    type       = string
    expression = optional(string)
  }))
  default  = []
  nullable = false

  validation {
    condition     = length(var.placement_constraints) <= 10
    error_message = "Maximum number of `placement_constraints` is `10`."
  }
  validation {
    condition = alltrue([
      for constraint in var.placement_constraints :
      contains(["distinctInstance", "memberOf"], constraint.type)
    ])
    error_message = "Valid values for `placement_constraints.type` are `distinctInstance`, `memberOf`."
  }
}

variable "placement_strategy" {
  description = <<EOF
  (Optional) A list of placement strategy rules for the service that are taken into consideration during task placement. The maximum number of `placement_strategy` is `5`. Each item of `placement_strategy` as defined below.
    (Required) `type` - The type of placement strategy. Valid values are `binpack`, `random`, `spread`.
    (Optional) `field` - The field to apply the placement strategy against.
  EOF
  type = list(object({
    type  = string
    field = optional(string)
  }))
  default  = []
  nullable = false

  validation {
    condition     = length(var.placement_strategy) <= 5
    error_message = "Maximum number of `placement_strategy` is `5`."
  }
  validation {
    condition = alltrue([
      for strategy in var.placement_strategy :
      contains(["binpack", "random", "spread"], strategy.type)
    ])
    error_message = "Valid values for `placement_strategy.type` are `binpack`, `random`, `spread`."
  }
}

variable "execute_command" {
  description = <<EOF
  (Optional) A configuration of the execute command (ECS Exec) for the ECS service. `execute_command` as defined below.
    (Optional) `enabled` - Whether to enable ECS Exec functionality for the tasks within the service. If true, this enables execute command functionality on all containers in the service tasks. Defaults to `false`.
  EOF
  type = object({
    enabled = optional(bool, false)
  })
  default  = {}
  nullable = false
}

variable "deployment" {
  description = <<EOF
  (Optional) A configuration of the deployment for the ECS service. `deployment` as defined below.
    (Optional) `scheduling_strategy` - The scheduling strategy to use for the deployment. Valid values are `REPLICA`, `DAEMON`. Note that Tasks using the `FARGATE` launch type or the `CODE_DEPLOY` or `EXTERNAL` deployment controller types don't support the `DAEMON` scheduling strategy. Defaults to `REPLICA`.
    (Optional) `desired_count` - The number of instances of the task definition to place and keep running during the deployment. Defaults to `1`. Only valid for services using the `REPLICA` scheduling strategy. Ignored after the service is created.
    (Optional) `controller_type` - The deployment controller type to use. Valid values are `ECS`, `CODE_DEPLOY`, `EXTERNAL`. Defaults to `ECS`.
    (Optional) `availability_zone_rebalancing_enabled` - Whether ECS automatically redistributes tasks within a service across Availability Zones (AZs) to mitigate the risk of impaired application availability due to underlying infrastructure failures and task lifecycle activities. Defaults to `false`.
    (Optional) `health_check_grace_period` - The period of time, in seconds, that the service scheduler ignores unhealthy Elastic Load Balancing, VPC Lattice, and container health checks after a task has first started. If you do not use any of the health checks, then `health_check_grace_period` is unused. If your service's tasks take a while to start and respond, you can specify a health check grace period of up to 2,147,483,647 seconds (about 69 years). During that time, the service scheduler ignores the health check status. This grace period can prevent the service scheduler from marking tasks as unhealthy and stopping them before they have time to come up.
    (Optional) `min_running_tasks_percent` - The lower limit (as a percentage of `desired_count`) of the number of running tasks that must remain running and healthy in a service during a deployment. Defaults to `100`. When `deployment.scheduling_strategy` is `DAEMON`, `min_running_tasks_percent` has to be less than `100`.
    (Optional) `max_running_tasks_percent` - The upper limit (as a percentage of `desired_count`) of the number of running tasks that can be running in a service during a deployment. Defaults to `200`. When `deployment.scheduling_strategy` is `DAEMON`, `max_running_tasks_percent` is always `100`.
    (Optional) `failure_detection` - A configuration of the deployment failure detection. `failure_detection` as defined below.
      (Optional) `circuit_breaker` - A configuration of the deployment circuit breaker. `circuit_breaker` as defined below.
        (Optional) `enabled` - Whether to enable the deployment circuit breaker logic. If the service can't reach a steady state because a task failed to launch, the deployment fails. Defaults to `true`.
        (Optional) `rollback_on_failure` - Whether to enable Amazon ECS to roll back the service if a service deployment failure is detected. If rollback is enabled, when a service deployment fails, the service is rolled back to the last deployment that completed successfully. Defaults to `true`.
      (Optional) `alarms` - A configuration of CloudWatch alarms-based deployment monitoring. `alarms` as defined below.
        (Optional) `enabled` - Whether to use CloudWatch alarm option in the service deployment process. If the CloudWatch alarm or alarms that you specify transition to the ALARM state, the deployment fails. Defaults to `false`.
        (Optional) `alarm_names` - A set of CloudWatch alarm names to monitor during deployment. Defaults to `[]`.
        (Optional) `rollback_on_failure` - Whether to configure Amazon ECS to roll back the service if a service deployment fails. Defaults to `true`.
  EOF
  type = object({
    scheduling_strategy                   = optional(string, "REPLICA")
    desired_count                         = optional(number, 1)
    controller_type                       = optional(string, "ECS")
    availability_zone_rebalancing_enabled = optional(bool, false)
    health_check_grace_period             = optional(number, 0)
    min_running_tasks_percent             = optional(number, 100)
    max_running_tasks_percent             = optional(number, 200)
    failure_detection = optional(object({
      circuit_breaker = optional(object({
        enabled             = optional(bool, true)
        rollback_on_failure = optional(bool, true)
      }), {})
      cloudwatch_alarms = optional(object({
        enabled             = optional(bool, false)
        alarm_names         = optional(set(string), [])
        rollback_on_failure = optional(bool, true)
      }), {})
    }), {})
  })
  default  = {}
  nullable = false

  validation {
    condition     = contains(["REPLICA", "DAEMON"], var.deployment.scheduling_strategy)
    error_message = "Valid values for `deployment.scheduling_strategy` are `REPLICA`, `DAEMON`."
  }
  validation {
    condition     = contains(["ECS", "CODE_DEPLOY", "EXTERNAL"], var.deployment.controller_type)
    error_message = "Valid values for `deployment.controller_type` are `ECS`, `CODE_DEPLOY`, `EXTERNAL`."
  }
  validation {
    condition = anytrue([
      var.deployment.scheduling_strategy != "DAEMON",
      var.deployment.scheduling_strategy == "DAEMON" && var.deployment.min_running_tasks_percent < 100,
    ])
    error_message = "`deployment.min_running_tasks_percent` must be less than 100 when `deployment.scheduling_strategy` is `DAEMON`."
  }
}

variable "network_configuration" {
  description = <<EOF
  (Optional) A network configuration for the service. Only applicable for tasks using the `awsvpc` network mode. `network_configuration` as defined below.
    (Required) `subnets` - A set of subnet IDs to associate with the task or service. Maximum of 16 subnets are allowed. All subnets must be from the same VPC.
    (Optional) `security_groups` - A set of security group IDs to associate with the task or service. Defaults to `[]`.
    (Optional) `public_ip_address_assignment_enabled` - Whether to assign a public IP address to the ENI. Defaults to `false`.
  EOF
  type = object({
    subnets                              = set(string)
    security_groups                      = optional(set(string), [])
    public_ip_address_assignment_enabled = optional(bool, false)
  })
  default  = null
  nullable = true
}

variable "default_security_group" {
  description = <<EOF
  (Optional) The configuration of the default security group for the ECS service. `default_security_group` block as defined below.
    (Optional) `enabled` - Whether to use the default security group. Defaults to `true`.
    (Optional) `name` - The name of the default security group. If not provided, the service name is used for the name of security group.
    (Optional) `description` - The description of the default security group. Defaults to `Managed by Terraform.`.
    (Optional) `ingress_rules` - A list of ingress rules in a security group. Defaults to `[]`. Each block of `ingress_rules` as defined below.
      (Optional) `id` - The ID of the ingress rule. This value is only used internally within Terraform code.
      (Optional) `description` - The description of the rule. Defaults to `Managed by Terraform.`.
      (Required) `protocol` - The protocol to match. If `protocol` is `-1`, the rule allows all protocols and ports. Omit `from_port` and `to_port`; explicitly supplied port values are ignored for this protocol.
      (Optional) `from_port` - The start of the TCP/UDP port range, or an ICMP/ICMPv6 type. Required for TCP and UDP; omit for protocol `-1`.
      (Optional) `to_port` - The end of the TCP/UDP port range, or an ICMP/ICMPv6 code. Required for TCP and UDP; omit for protocol `-1`.
      (Optional) `ipv4_cidrs` - The IPv4 network ranges to allow, in CIDR notation.
      (Optional) `ipv6_cidrs` - The IPv6 network ranges to allow, in CIDR notation.
      (Optional) `prefix_lists` - The prefix list IDs to allow.
      (Optional) `security_groups` - The source security group IDs to allow.
      (Optional) `self` - Whether the security group itself will be added as a source to this ingress rule.
    (Optional) `egress_rules` - A list of egress rules in a security group. Defaults to `[{ id = "default", protocol = -1, from_port = 1, to_port=65535, ipv4_cidrs = ["0.0.0.0/0"] }]`. Each block of `egress_rules` as defined below.
      (Required) `id` - The ID of the egress rule. This value is only used internally within Terraform code.
      (Optional) `description` - The description of the rule. Defaults to `Managed by Terraform.`.
      (Required) `protocol` - The protocol to match. If `protocol` is `-1`, the rule allows all protocols and ports. Omit `from_port` and `to_port`; explicitly supplied port values are ignored for this protocol.
      (Optional) `from_port` - The start of the TCP/UDP port range, or an ICMP/ICMPv6 type. Required for TCP and UDP; omit for protocol `-1`.
      (Optional) `to_port` - The end of the TCP/UDP port range, or an ICMP/ICMPv6 code. Required for TCP and UDP; omit for protocol `-1`.
      (Optional) `ipv4_cidrs` - The IPv4 network ranges to allow, in CIDR notation.
      (Optional) `ipv6_cidrs` - The IPv6 network ranges to allow, in CIDR notation.
      (Optional) `prefix_lists` - The prefix list IDs to allow.
      (Optional) `security_groups` - The destination security group IDs to allow.
      (Optional) `self` - Whether the security group itself will be added as a destination to this egress rule.
  EOF
  type = object({
    enabled     = optional(bool, true)
    name        = optional(string)
    description = optional(string, "Managed by Terraform.")
    ingress_rules = optional(
      list(object({
        id              = optional(string)
        description     = optional(string, "Managed by Terraform.")
        protocol        = string
        from_port       = optional(number)
        to_port         = optional(number)
        ipv4_cidrs      = optional(list(string), [])
        ipv6_cidrs      = optional(list(string), [])
        prefix_lists    = optional(list(string), [])
        security_groups = optional(list(string), [])
        self            = optional(bool, false)
      })),
      []
    )
    egress_rules = optional(
      list(object({
        id              = string
        description     = optional(string, "Managed by Terraform.")
        protocol        = string
        from_port       = optional(number)
        to_port         = optional(number)
        ipv4_cidrs      = optional(list(string), [])
        ipv6_cidrs      = optional(list(string), [])
        prefix_lists    = optional(list(string), [])
        security_groups = optional(list(string), [])
        self            = optional(bool, false)
      })),
      [{
        id          = "default"
        description = "Allow all outbound traffic."
        protocol    = "-1"
        from_port   = 1
        to_port     = 65535
        ipv4_cidrs  = ["0.0.0.0/0"]
      }]
    )
  })
  default  = {}
  nullable = false
}

variable "load_balancers" {
  description = <<EOF
  (Optional) A list of load balancer configurations for the service. Each item of `load_balancers` as defined below.
    (Required) `target_group` - The ARN of the target group.
    (Required) `container` - A configuration of the container to associate with the load balancer. `container` as defined below.
      (Required) `name` - The name of the container to associate with the load balancer.
      (Required) `port` - The port on the container to associate with the load balancer.
  EOF
  type = list(object({
    target_group = string
    container = object({
      name = string
      port = number
    })
  }))
  default  = []
  nullable = false
}

variable "service_connect" {
  description = <<EOF
  (Optional) A configuration of Service Connect for the ECS service. `service_connect` as defined below.
    (Optional) `enabled` - Whether to enable Service Connect. Defaults to `false`.
    (Optional) `namespace` - The ARN of the AWS Cloud Map namespace to use for Service Connect. If not provided, the cluster default namespace is used.
    (Optional) `log_configuration` - A log configuration for the Service Connect proxy. `log_configuration` as defined below.
      (Required) `log_driver` - The log driver to use for the Service Connect proxy.
      (Optional) `options` - The configuration options to send to the log driver. Defaults to `{}`.
      (Optional) `secret_options` - A list of secrets to pass to the log configuration. Each item of `secret_options` as defined below.
        (Required) `name` - The name of the secret.
        (Required) `value_from` - The ARN of the Secrets Manager secret or SSM Parameter Store parameter.
    (Optional) `services` - A list of Service Connect service configurations. Each item of `services` as defined below.
      (Required) `port_name` - The name of one of the `portMappings` from all the containers in the task definition.
      (Optional) `discovery_name` - The name of the new AWS Cloud Map service that ECS creates for this service.
      (Optional) `ingress_port_override` - The port number for the Service Connect proxy to listen on.
      (Optional) `client_alias` - A configuration of the client alias for the service. `client_alias` as defined below.
        (Required) `port` - The listening port number for the Service Connect proxy.
        (Optional) `dns_name` - The DNS name of the service.
  EOF
  type = object({
    enabled   = optional(bool, false)
    namespace = optional(string)
    log_configuration = optional(object({
      log_driver = string
      options    = optional(map(string), {})
      secret_options = optional(list(object({
        name       = string
        value_from = string
      })), [])
    }))
    services = optional(list(object({
      port_name             = string
      discovery_name        = optional(string)
      ingress_port_override = optional(number)
      client_alias = optional(object({
        port     = number
        dns_name = optional(string)
      }))
    })), [])
  })
  default  = {}
  nullable = false
}

variable "service_registries" {
  description = <<EOF
  (Optional) A configuration of the service discovery registries for the service. `service_registries` as defined below.
    (Required) `registry_arn` - The ARN of the Service Registry.
    (Optional) `port` - The port value used if your Service Discovery service specified an SRV record.
    (Optional) `container_name` - The container name value already specified in the task definition.
    (Optional) `container_port` - The container port value already specified in the task definition.
  EOF
  type = object({
    registry_arn   = string
    port           = optional(number)
    container_name = optional(string)
    container_port = optional(number)
  })
  default  = null
  nullable = true
}

variable "force_delete" {
  description = "(Optional) Whether to delete the service even if it wasn't scaled down to zero tasks. Only valid for services using the `REPLICA` scheduling strategy. Defaults to `false`."
  type        = bool
  default     = false
  nullable    = false
}

variable "force_new_deployment" {
  description = "(Optional) Whether to enable to force a new task deployment of the service. This can be used to update tasks to use a newer Docker image with same image/tag combination (e.g., `myimage:latest`), roll Fargate tasks onto a newer platform version, or immediately deploy `ordered_placement_strategy` and `placement_constraints` updates. Defaults to `false`."
  type        = bool
  default     = false
  nullable    = false
}

variable "triggers_to_redeployment" {
  description = "(Optional) A map of arbitrary keys and values that, when changed, will trigger an in-place update (redeployment). Useful with `plantimestamp()`. Defaults to `{}`."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "wait_for_steady_state" {
  description = "(Optional) Whether Terraform should wait for the service to reach a steady state before continuing. Defaults to `true`."
  type        = bool
  default     = true
  nullable    = false
}

variable "auto_scaling" {
  description = <<EOF
  (Optional) A configuration of the auto scaling for the service. Application Auto Scaling adjusts the desired count of the service between `min_count` and `max_count`, and `deployment.desired_count` is ignored after the service is created. Only supported for services using the `REPLICA` scheduling strategy. `auto_scaling` as defined below.
    (Optional) `enabled` - Whether to enable auto scaling. Defaults to `false`.
    (Optional) `min_count` - The minimum number of tasks. Scaling policies do not scale in below this value. Defaults to `1`.
    (Optional) `max_count` - The maximum number of tasks. Scaling policies do not scale out above this value. Defaults to `1`.
    (Optional) `suspension` - The configuration to suspend the scaling activities of the service. Application Auto Scaling turns off scale-in during deployments, except for the `EXTERNAL` deployment controller; use it to suspend scale-out as well, for example during a deployment or an incident. `suspension` as defined below.
      (Optional) `scale_in` - Whether to suspend the scale-in activities triggered by scaling policies. Defaults to `false`.
      (Optional) `scale_out` - Whether to suspend the scale-out activities triggered by scaling policies. Defaults to `false`.
      (Optional) `scheduled_scaling` - Whether to suspend the scaling activities of scheduled actions. Defaults to `false`.
    (Optional) `target_tracking_policies` - A list of target tracking scaling policies. A target tracking policy adjusts the number of tasks to keep a metric at the target value. Each policy must track a different metric. Each item of `target_tracking_policies` as defined below.
      (Required) `name` - The name of the scaling policy. Must be unique across `target_tracking_policies`, `step_scaling_policies` and `predictive_scaling_policies`.
      (Optional) `metric` - The predefined metric type. Exactly one of `metric`, `custom_metric` or `custom_metric_data_queries` is required. Valid values are `CPU`, `CPU_HIGH_RESOLUTION`, `MEMORY`, `MEMORY_HIGH_RESOLUTION`, `ALB_REQUEST_COUNT`.
        `CPU` - The average CPU utilization of the service (`ECSServiceAverageCPUUtilization`).
        `CPU_HIGH_RESOLUTION` - The average CPU utilization of the service at 20-second resolution (`ECSServiceAverageCPUUtilizationHighResolution`). Requires the 20-second resolution of the `CPUUtilization` metric on the service, which this module does not configure.
        `MEMORY` - The average memory utilization of the service (`ECSServiceAverageMemoryUtilization`).
        `MEMORY_HIGH_RESOLUTION` - The average memory utilization of the service at 20-second resolution (`ECSServiceAverageMemoryUtilizationHighResolution`). Requires the 20-second resolution of the `MemoryUtilization` metric on the service, which this module does not configure.
        `ALB_REQUEST_COUNT` - The number of requests per task from the target group of an Application Load Balancer (`ALBRequestCountPerTarget`). Not supported for the `CODE_DEPLOY` deployment controller.
      (Required) `target_value` - The target value for the metric.
      (Optional) `custom_metric` - The CloudWatch metric to track. Exactly one of `metric`, `custom_metric` or `custom_metric_data_queries` is required. The metric must change in inverse proportion to the number of tasks. `custom_metric` as defined below.
        (Required) `namespace` - The namespace of the metric.
        (Required) `name` - The name of the metric.
        (Optional) `dimensions` - A map of the dimensions of the metric. Defaults to `{}`.
        (Optional) `statistic` - The statistic of the metric. Valid values are `Average`, `Minimum`, `Maximum`, `SampleCount` and `Sum`. Defaults to `Average`.
        (Optional) `unit` - The unit of the metric. If provided, must match the unit of the published metric.
      (Optional) `custom_metric_data_queries` - A list of CloudWatch metric data queries to track the result of a metric math expression, such as the backlog per task. Exactly one of `metric`, `custom_metric` or `custom_metric_data_queries` is required. The final expression must return a single time series that changes in inverse proportion to the number of tasks. Each item of `custom_metric_data_queries` as defined below.
        (Required) `id` - A short name of the query, unique in the policy, to refer to the query in `expression`. Must start with a lowercase letter, and contain only letters, numbers and underscores.
        (Optional) `expression` - A math expression on the other queries, such as `m1 / m2`. Exactly one of `expression` or `metric` is required.
        (Optional) `metric` - The CloudWatch metric to query. Exactly one of `expression` or `metric` is required. `metric` as defined below.
          (Required) `namespace` - The namespace of the metric.
          (Required) `name` - The name of the metric.
          (Optional) `dimensions` - A map of the dimensions of the metric. Defaults to `{}`.
          (Required) `statistic` - The statistic of the metric, such as `Average` and `Sum`.
          (Optional) `unit` - The unit of the metric. If provided, must match the unit of the published metric.
        (Optional) `label` - A human-readable label of the query.
        (Optional) `return_data` - Whether the query returns the data of the metric to track. With math expressions, set `true` only for the final expression and `false` for the others. Defaults to `true`.
      (Optional) `scale_in_cooldown` - The amount of time (in seconds) after a scale-in activity completes before another can start. Defaults to `300`.
      (Optional) `scale_out_cooldown` - The amount of time (in seconds) after a scale-out activity completes before another can start. Defaults to `300`.
      (Optional) `alb_resource_label` - The resource label to identify the target group, in the format `{load-balancer-arn-suffix}/{target-group-arn-suffix}`. Required when `metric` is `ALB_REQUEST_COUNT`. The target group must be attached to the service with `load_balancers`.
      (Optional) `disable_scale_in` - Whether scale in by the target tracking policy is disabled. Defaults to `false`.
    (Optional) `step_scaling_policies` - A list of step scaling policies. A step scaling policy adjusts the number of tasks by steps that depend on the size of the alarm breach. The policy does nothing until a CloudWatch alarm invokes it; create the alarm outside of this module and set the policy ARN from the `auto_scaling` output as an alarm action. Each item of `step_scaling_policies` as defined below.
      (Required) `name` - The name of the scaling policy. Must be unique across `target_tracking_policies`, `step_scaling_policies` and `predictive_scaling_policies`.
      (Required) `adjustment_type` - How to apply `adjustment` of `steps`. Valid values are `ChangeInCapacity` to add or remove the number of tasks, `PercentChangeInCapacity` to add or remove the percentage of the current number of tasks, and `ExactCapacity` to set the number of tasks.
      (Required) `steps` - A list of the step adjustments. The bounds are the difference between the metric and the alarm threshold. For example, with a threshold of `60`, `lower_bound = 0` and `upper_bound = 10` mean a metric from `60` to `70`. Each item of `steps` as defined below.
        (Optional) `lower_bound` - The lower bound of the difference between the metric and the alarm threshold. If not provided, the step has no lower bound.
        (Optional) `upper_bound` - The upper bound of the difference between the metric and the alarm threshold. Must be greater than `lower_bound`. If not provided, the step has no upper bound.
        (Required) `adjustment` - The amount to scale by when the metric is within the step. With `ChangeInCapacity` and `PercentChangeInCapacity`, a positive value scales out, and a negative value scales in. With `ExactCapacity`, the number of tasks to set.
      (Optional) `cooldown` - The amount of time (in seconds) to wait for a previous scaling activity of the policy to take effect. If not provided, `300` is used.
      (Optional) `metric_aggregation_type` - The aggregation type of the metric. Valid values are `Average`, `Minimum` and `Maximum`. Defaults to `Average`.
      (Optional) `min_adjustment_magnitude` - The minimum number of tasks to adjust by when `adjustment_type` is `PercentChangeInCapacity`. Can be set only when `adjustment_type` is `PercentChangeInCapacity`.
    (Optional) `predictive_scaling_policies` - A list of predictive scaling policies. A predictive scaling policy forecasts the load from at least 24 hours of metric history and scales out ahead of it. It does not scale in by itself, so use it with a target tracking or step scaling policy. Each item of `predictive_scaling_policies` as defined below.
      (Required) `name` - The name of the scaling policy. Must be unique across `target_tracking_policies`, `step_scaling_policies` and `predictive_scaling_policies`.
      (Optional) `metric` - The metric pair type to forecast and scale on. Either `metric`, or one load metric (`load_metric` or `custom_load_metric_data_queries`) and one scaling metric (`scaling_metric` or `custom_scaling_metric_data_queries`) is required. Valid values are `CPU`, `MEMORY`, `ALB_REQUEST_COUNT`.
        `CPU` - The CPU utilization of the service (`ECSServiceCPUUtilization`).
        `MEMORY` - The memory utilization of the service (`ECSServiceMemoryUtilization`).
        `ALB_REQUEST_COUNT` - The number of requests from the target group of an Application Load Balancer (`ALBRequestCount`).
      (Optional) `load_metric` - The predefined load metric type, the total load to forecast. Cannot be set with `metric` or `custom_load_metric_data_queries`. Valid values are `CPU`, `MEMORY`, `ALB_REQUEST_COUNT`.
        `CPU` - The total CPU utilization of the service (`ECSServiceTotalCPUUtilization`).
        `MEMORY` - The total memory utilization of the service (`ECSServiceTotalMemoryUtilization`).
        `ALB_REQUEST_COUNT` - The number of requests to the target group of an Application Load Balancer (`TotalALBRequestCount`).
      (Optional) `scaling_metric` - The predefined scaling metric type, the utilization to keep at `target_value`. Cannot be set with `metric` or `custom_scaling_metric_data_queries`. Valid values are `CPU`, `MEMORY`, `ALB_REQUEST_COUNT`.
        `CPU` - The average CPU utilization of the service (`ECSServiceAverageCPUUtilization`).
        `MEMORY` - The average memory utilization of the service (`ECSServiceAverageMemoryUtilization`).
        `ALB_REQUEST_COUNT` - The number of requests per task from the target group of an Application Load Balancer (`ALBRequestCountPerTarget`).
      (Required) `target_value` - The target value for the scaling metric.
      (Optional) `alb_resource_label` - The resource label to identify the target group, in the format `{load-balancer-arn-suffix}/{target-group-arn-suffix}`. Required when `metric`, `load_metric` or `scaling_metric` is `ALB_REQUEST_COUNT`. The target group must be attached to the service with `load_balancers`.
      (Optional) `custom_load_metric_data_queries` - A list of CloudWatch metric data queries for the load metric, such as the number of messages sent to a queue. Cannot be set with `metric` or `load_metric`. Each item is the same as an item of `custom_metric_data_queries` of `target_tracking_policies`.
      (Optional) `custom_scaling_metric_data_queries` - A list of CloudWatch metric data queries for the scaling metric, which must change in inverse proportion to the number of tasks. Cannot be set with `metric` or `scaling_metric`. Each item is the same as an item of `custom_metric_data_queries` of `target_tracking_policies`.
      (Optional) `custom_capacity_metric_data_queries` - A list of CloudWatch metric data queries for the number of tasks of the service, such as `RunningTaskCount` of Container Insights. Each item is the same as an item of `custom_metric_data_queries` of `target_tracking_policies`.
      (Optional) `mode` - The mode of the predictive scaling policy. Valid values are `ForecastOnly` and `ForecastAndScale`. Start with `ForecastOnly` to evaluate the forecast before it scales the service. Defaults to `ForecastOnly`.
      (Optional) `scheduling_buffer_time` - The amount of time (in seconds) to scale out ahead of the forecast. Valid values are from `0` to `3600`. If not provided, `300` is used.
      (Optional) `max_capacity_breach_behavior` - The behavior when the forecast number of tasks approaches or exceeds `max_count`. Valid values are `HonorMaxCapacity` and `IncreaseMaxCapacity`. Defaults to `HonorMaxCapacity`.
      (Optional) `max_capacity_buffer` - The size of the buffer, in percent of the forecast number of tasks, when the forecast is close to or exceeds `max_count`. Required when `max_capacity_breach_behavior` is `IncreaseMaxCapacity`, and cannot be set otherwise. Valid values are from `0` to `100`.
    (Optional) `scheduled_actions` - A list of scheduled actions. A scheduled action changes `min_count` and `max_count` at the scheduled time, and scaling policies keep working within the new range. Terraform reverts the range to `min_count` and `max_count` of `auto_scaling` on the next apply. Each item of `scheduled_actions` as defined below.
      (Required) `name` - The name of the scheduled action. Must be unique in `scheduled_actions`.
      (Required) `schedule` - The schedule of the action. Supports `at(yyyy-mm-ddThh:mm:ss)` for a one-time action, `rate(value unit)` and `cron(fields)` for a recurring action.
      (Optional) `timezone` - The time zone of `at()` and `cron()` expressions in `schedule`, such as `Asia/Seoul`. Cannot be set with `start_time` or `end_time`. If not provided, `UTC` is used.
      (Optional) `start_time` - The date and time to start the recurring schedule, in RFC 3339 format such as `2026-01-01T00:00:00Z`. Cannot be set with `timezone`.
      (Optional) `end_time` - The date and time to end the recurring schedule, in RFC 3339 format such as `2026-01-01T00:00:00Z`. Cannot be set with `timezone`.
      (Optional) `min_count` - The minimum number of tasks to set at the scheduled time. At least one of `min_count` or `max_count` is required.
      (Optional) `max_count` - The maximum number of tasks to set at the scheduled time. At least one of `min_count` or `max_count` is required.
  EOF
  type = object({
    enabled   = optional(bool, false)
    min_count = optional(number, 1)
    max_count = optional(number, 1)
    suspension = optional(object({
      scale_in          = optional(bool, false)
      scale_out         = optional(bool, false)
      scheduled_scaling = optional(bool, false)
    }), {})
    target_tracking_policies = optional(list(object({
      name         = string
      metric       = optional(string)
      target_value = number
      custom_metric = optional(object({
        namespace  = string
        name       = string
        dimensions = optional(map(string), {})
        statistic  = optional(string, "Average")
        unit       = optional(string)
      }))
      custom_metric_data_queries = optional(list(object({
        id         = string
        expression = optional(string)
        metric = optional(object({
          namespace  = string
          name       = string
          dimensions = optional(map(string), {})
          statistic  = string
          unit       = optional(string)
        }))
        label       = optional(string)
        return_data = optional(bool, true)
      })))
      scale_in_cooldown  = optional(number, 300)
      scale_out_cooldown = optional(number, 300)
      alb_resource_label = optional(string)
      disable_scale_in   = optional(bool, false)
    })), [])
    step_scaling_policies = optional(list(object({
      name            = string
      adjustment_type = string
      steps = list(object({
        lower_bound = optional(number)
        upper_bound = optional(number)
        adjustment  = number
      }))
      cooldown                 = optional(number)
      metric_aggregation_type  = optional(string, "Average")
      min_adjustment_magnitude = optional(number)
    })), [])
    predictive_scaling_policies = optional(list(object({
      name               = string
      metric             = optional(string)
      load_metric        = optional(string)
      scaling_metric     = optional(string)
      target_value       = number
      alb_resource_label = optional(string)
      custom_load_metric_data_queries = optional(list(object({
        id         = string
        expression = optional(string)
        metric = optional(object({
          namespace  = string
          name       = string
          dimensions = optional(map(string), {})
          statistic  = string
          unit       = optional(string)
        }))
        label       = optional(string)
        return_data = optional(bool, true)
      })))
      custom_scaling_metric_data_queries = optional(list(object({
        id         = string
        expression = optional(string)
        metric = optional(object({
          namespace  = string
          name       = string
          dimensions = optional(map(string), {})
          statistic  = string
          unit       = optional(string)
        }))
        label       = optional(string)
        return_data = optional(bool, true)
      })))
      custom_capacity_metric_data_queries = optional(list(object({
        id         = string
        expression = optional(string)
        metric = optional(object({
          namespace  = string
          name       = string
          dimensions = optional(map(string), {})
          statistic  = string
          unit       = optional(string)
        }))
        label       = optional(string)
        return_data = optional(bool, true)
      })))
      mode                         = optional(string, "ForecastOnly")
      scheduling_buffer_time       = optional(number)
      max_capacity_breach_behavior = optional(string, "HonorMaxCapacity")
      max_capacity_buffer          = optional(number)
    })), [])
    scheduled_actions = optional(list(object({
      name       = string
      schedule   = string
      timezone   = optional(string)
      start_time = optional(string)
      end_time   = optional(string)
      min_count  = optional(number)
      max_count  = optional(number)
    })), [])
  })
  default  = {}
  nullable = false

  validation {
    condition     = !var.auto_scaling.enabled || var.deployment.scheduling_strategy == "REPLICA"
    error_message = "`auto_scaling` is only supported for services using the `REPLICA` scheduling strategy. A `DAEMON` service runs one task on each container instance."
  }
  validation {
    condition = alltrue([
      for policy in var.auto_scaling.target_tracking_policies :
      length([
        for metric in [policy.metric, policy.custom_metric, policy.custom_metric_data_queries] :
        metric
        if metric != null
      ]) == 1
    ])
    error_message = "Each of `auto_scaling.target_tracking_policies` requires exactly one of `metric`, `custom_metric` or `custom_metric_data_queries`."
  }
  validation {
    condition = alltrue([
      for policy in var.auto_scaling.target_tracking_policies :
      contains(keys(local.auto_scaling_target_tracking_metrics), policy.metric)
      if policy.metric != null
    ])
    error_message = "Valid values for `auto_scaling.target_tracking_policies.metric` are `CPU`, `CPU_HIGH_RESOLUTION`, `MEMORY`, `MEMORY_HIGH_RESOLUTION`, `ALB_REQUEST_COUNT`."
  }
  validation {
    condition = alltrue([
      for policy in var.auto_scaling.target_tracking_policies :
      policy.metric != "ALB_REQUEST_COUNT" || policy.alb_resource_label != null
    ])
    error_message = "`auto_scaling.target_tracking_policies.alb_resource_label` is required when `metric` is `ALB_REQUEST_COUNT`."
  }
  validation {
    condition = alltrue([
      for policy in var.auto_scaling.target_tracking_policies :
      anytrue([
        for lb in var.load_balancers :
        endswith(policy.alb_resource_label, "/${provider::aws::arn_parse(lb.target_group).resource}")
      ])
      if policy.metric == "ALB_REQUEST_COUNT" && policy.alb_resource_label != null
    ])
    error_message = "`auto_scaling.target_tracking_policies.alb_resource_label` must identify a target group attached to the service with `load_balancers`."
  }
  validation {
    condition = (length(var.auto_scaling.target_tracking_policies)
      == length(distinct([
        for policy in var.auto_scaling.target_tracking_policies :
        jsonencode([
          policy.metric,
          policy.metric == "ALB_REQUEST_COUNT" ? policy.alb_resource_label : null,
          policy.custom_metric,
          policy.custom_metric_data_queries,
        ])
      ]))
    )
    error_message = "Each of `auto_scaling.target_tracking_policies` must track a different metric."
  }
  validation {
    condition = (var.deployment.controller_type != "CODE_DEPLOY"
      || alltrue([
        for policy in var.auto_scaling.target_tracking_policies :
        policy.metric != "ALB_REQUEST_COUNT"
      ])
    )
    error_message = "`auto_scaling.target_tracking_policies.metric` cannot be `ALB_REQUEST_COUNT` for the `CODE_DEPLOY` deployment controller."
  }
  validation {
    condition = alltrue([
      for policy in var.auto_scaling.predictive_scaling_policies :
      (policy.metric != null
        ? alltrue([
          policy.load_metric == null,
          policy.custom_load_metric_data_queries == null,
          policy.scaling_metric == null,
          policy.custom_scaling_metric_data_queries == null,
        ])
        : alltrue([
          (policy.load_metric != null) != (policy.custom_load_metric_data_queries != null),
          (policy.scaling_metric != null) != (policy.custom_scaling_metric_data_queries != null),
        ])
      )
    ])
    error_message = "Each of `auto_scaling.predictive_scaling_policies` requires either `metric`, or one load metric (`load_metric` or `custom_load_metric_data_queries`) and one scaling metric (`scaling_metric` or `custom_scaling_metric_data_queries`)."
  }
  validation {
    condition = alltrue(flatten([
      for policy in var.auto_scaling.predictive_scaling_policies : [
        for metric in [policy.metric, policy.load_metric, policy.scaling_metric] :
        contains(["CPU", "MEMORY", "ALB_REQUEST_COUNT"], metric)
        if metric != null
      ]
    ]))
    error_message = "Valid values for `metric`, `load_metric` and `scaling_metric` of `auto_scaling.predictive_scaling_policies` are `CPU`, `MEMORY`, `ALB_REQUEST_COUNT`."
  }
  validation {
    condition = alltrue([
      for policy in var.auto_scaling.predictive_scaling_policies :
      !contains([policy.metric, policy.load_metric, policy.scaling_metric], "ALB_REQUEST_COUNT") || policy.alb_resource_label != null
    ])
    error_message = "`auto_scaling.predictive_scaling_policies.alb_resource_label` is required when `metric`, `load_metric` or `scaling_metric` is `ALB_REQUEST_COUNT`."
  }
  validation {
    condition = alltrue([
      for policy in var.auto_scaling.predictive_scaling_policies :
      anytrue([
        for lb in var.load_balancers :
        endswith(policy.alb_resource_label, "/${provider::aws::arn_parse(lb.target_group).resource}")
      ])
      if contains([policy.metric, policy.load_metric, policy.scaling_metric], "ALB_REQUEST_COUNT") && policy.alb_resource_label != null
    ])
    error_message = "`auto_scaling.predictive_scaling_policies.alb_resource_label` must identify a target group attached to the service with `load_balancers`."
  }
}

variable "timeouts" {
  description = "(Optional) How long to wait for the ECS Service to be created/updated/deleted."
  type = object({
    create = optional(string, "20m")
    update = optional(string, "20m")
    delete = optional(string, "20m")
  })
  default  = {}
  nullable = false
}

variable "tags" {
  description = "(Optional) A map of tags to add to all resources."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "module_tags_enabled" {
  description = "(Optional) Whether to create AWS Resource Tags for the module information."
  type        = bool
  default     = true
  nullable    = false
}


###################################################
# Resource Group
###################################################

variable "resource_group" {
  description = <<EOF
  (Optional) A configuration of Resource Group for this module. `resource_group` as defined below.
    (Optional) `enabled` - Whether to create Resource Group to find and group AWS resources which are created by this module. Defaults to `true`.
    (Optional) `name` - The name of Resource Group. A Resource Group name can have a maximum of 127 characters, including letters, numbers, hyphens, dots, and underscores. The name cannot start with `AWS` or `aws`. If not provided, a name will be generated using the module name and instance name.
    (Optional) `description` - The description of Resource Group. Defaults to `Managed by Terraform.`.
  EOF
  type = object({
    enabled     = optional(bool, true)
    name        = optional(string, "")
    description = optional(string, "Managed by Terraform.")
  })
  default  = {}
  nullable = false
}
