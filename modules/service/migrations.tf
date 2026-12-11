# INFO: 2026-12-12 - Manage auto scaling with `scalable-target` module
moved {
  from = aws_appautoscaling_target.this[0]
  to   = module.auto_scaling[0].aws_appautoscaling_target.this
}

moved {
  from = aws_appautoscaling_policy.this
  to   = module.auto_scaling[0].aws_appautoscaling_policy.target_tracking
}
