# An early-warning email if AWS spending climbs — e.g. a forgotten EKS cluster.
# It only warns; it doesn't stop anything (the project's $20 spend limit is the
# hard stop). Lives in foundation/ so it keeps watching between sessions.

# The address the warnings go to. Deliberately has no value here, so it never
# ends up in git: set it in terraform.tfvars (gitignored), e.g.
#   alert_email = "you@example.com"
variable "alert_email" {
  description = "Email address that receives the budget warnings"
  type        = string
}

resource "aws_budgets_budget" "monthly" {
  name         = "nanalu-monthly"
  budget_type  = "COST"
  limit_amount = "10"
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  # Count usage BEFORE credits are applied. Our usage is paid by credits, and
  # counting after them would mean no warning until the credits are used up.
  cost_types {
    include_credit = false
    include_refund = false
  }

  # Warning 1: $5 actually spent this month.
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 50
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.alert_email]
  }

  # Warning 2: AWS predicts the month will end above $10 — the early one, e.g.
  # a day or two into a cluster that was left running.
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.alert_email]
  }
}
