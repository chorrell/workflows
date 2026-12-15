terraform {
  required_version = ">= 1.16"
}

# Each variable's validation fails the plan if the workflow didn't pass its value through.
variable "plain" {
  description = "Set by the self-test through the env input"
  type        = string

  validation {
    condition     = var.plain == "a=b c"
    error_message = "The env input did not reach Terraform intact."
  }
}

variable "secret" {
  description = "Set by the self-test through the SECRET_ENV secret"
  type        = string
  sensitive   = true

  validation {
    condition     = var.secret == "fixture-100%-value"
    error_message = "SECRET_ENV did not reach Terraform intact."
  }
}

variable "create" {
  description = "Plan a resource. True for the plan self-test, false for drift, which must find nothing."
  type        = bool
}

resource "terraform_data" "fixture" {
  count = var.create ? 1 : 0
  input = var.plain
}
