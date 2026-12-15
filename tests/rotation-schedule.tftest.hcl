##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

mock_provider "aws" {
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }

  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }

  mock_data "aws_lambda_function" {
    defaults = { arn = "arn:aws:lambda:us-east-1:123456789012:function:rotation-test" }
  }

  mock_data "aws_secretsmanager_secrets" {
    defaults = { names = [] }
  }

  mock_data "aws_secretsmanager_secret_versions" {
    defaults = {
      versions = [{
        created_time       = "2026-01-01T00:00:00Z"
        last_accessed_date = "2026-01-01T00:00:00Z"
        version_id         = "mock-current-version"
        version_stages     = ["AWSCURRENT"]
      }]
    }
  }

  mock_data "aws_secretsmanager_secret_version" {
    defaults = { secret_string = "{\"password\":\"mock-stored-password\"}" }
  }
}
mock_provider "mysql" {}

variables {
  org = {
    organization_name = "cloudopsworks"
    organization_unit = "platform"
    environment_type  = "testing"
    environment_name  = "test"
  }

  direct = {
    server_name = "rotation-test"
    host        = "127.0.0.1"
    port        = 3306
    username    = "root"
    password    = "test-password"
    engine      = "mysql"
    db_name     = "mysql"
  }

  databases = {
    shared = {
      name         = "appdb"
      create_owner = true
    }
    no_owner = {
      name         = "no_owner"
      create_owner = false
    }
  }

  users = {
    reader = {
      name   = "app_reader"
      grant  = "readonly"
      db_ref = "shared"
    }
  }
}

run "no_lambda_preserves_password_management" {
  command = plan

  assert {
    condition = (
      length(data.aws_lambda_function.rotation_function) == 0 &&
      length(aws_secretsmanager_secret_rotation.owner) == 0 &&
      length(aws_secretsmanager_secret_rotation.user) == 0 &&
      length(aws_secretsmanager_secret_version.owner) == 1 &&
      length(aws_secretsmanager_secret_version.user) == 1
    )
    error_message = "Without a Lambda the existing Terraform-managed owner and user secrets must remain in use."
  }
}

run "lambda_keeps_default_day_schedule" {
  command = plan

  variables {
    rotation_lambda_name = "rotation-test"
  }

  assert {
    condition = (
      keys(aws_secretsmanager_secret_rotation.owner) == ["shared"] &&
      keys(aws_secretsmanager_secret_rotation.user) == ["reader"]
    )
    error_message = "Only the managed owner and reader should be eligible for rotation."
  }

  assert {
    condition = alltrue([
      for rotation in [aws_secretsmanager_secret_rotation.owner["shared"], aws_secretsmanager_secret_rotation.user["reader"]] :
      rotation.rotation_rules[0].automatically_after_days == 90 &&
      (rotation.rotation_rules[0].schedule_expression == null || rotation.rotation_rules[0].schedule_expression == "") &&
      rotation.rotation_rules[0].duration == "1h" && !rotation.rotate_immediately
    ])
    error_message = "Omitting the expression must preserve the exact legacy rotation defaults."
  }
}

run "schedule_reuses_the_current_stored_passwords" {
  command = plan

  variables {
    rotation_lambda_name         = "rotation-test"
    rotation_schedule_expression = "rate(1 day)"
  }

  override_data {
    target = data.aws_secretsmanager_secrets.owner
    values = { names = ["existing-owner"] }
  }

  override_data {
    target = data.aws_secretsmanager_secrets.user
    values = { names = ["existing-reader"] }
  }

  assert {
    condition = (
      jsondecode(aws_secretsmanager_secret_version.owner_rotated["shared"].secret_string).password == "mock-stored-password" &&
      jsondecode(aws_secretsmanager_secret_version.user_rotated["reader"].secret_string).password == "mock-stored-password"
    )
    error_message = "Configuring a schedule must not re-seed existing owner or user credentials."
  }
}

run "lambda_keeps_custom_day_schedule" {
  command = plan

  variables {
    rotation_lambda_name     = "rotation-test"
    password_rotation_period = 37
  }

  assert {
    condition = alltrue([
      for rotation in [aws_secretsmanager_secret_rotation.owner["shared"], aws_secretsmanager_secret_rotation.user["reader"]] :
      rotation.rotation_rules[0].automatically_after_days == 37
    ])
    error_message = "Both rotation rules must use the caller's day interval."
  }
}

run "cron_overrides_the_day_rule" {
  command = plan

  variables {
    rotation_lambda_name         = "rotation-test"
    rotation_schedule_expression = "  cron(0 3 * * ? *)  "
    password_rotation_period     = 37
    rotation_duration            = "2h"
    rotate_immediately           = true
  }

  assert {
    condition = alltrue([
      for rotation in [aws_secretsmanager_secret_rotation.owner["shared"], aws_secretsmanager_secret_rotation.user["reader"]] :
      rotation.rotation_rules[0].schedule_expression == "cron(0 3 * * ? *)" &&
      (rotation.rotation_rules[0].automatically_after_days == null || rotation.rotation_rules[0].automatically_after_days == 0) &&
      rotation.rotation_rules[0].duration == "2h" && rotation.rotate_immediately &&
      rotation.rotation_lambda_arn == data.aws_lambda_function.rotation_function[0].arn
    ])
    error_message = "The cron schedule must replace days only, preserving the other settings for both secrets."
  }

  assert {
    condition = (
      toset(keys(aws_secretsmanager_secret_rotation.owner)) == toset(["shared"]) &&
      toset(keys(aws_secretsmanager_secret_rotation.user)) == toset(["reader"])
    )
    error_message = "Only the eligible owner and user must be scheduled for rotation."
  }
}

run "rate_overrides_the_day_rule" {
  command = plan

  variables {
    rotation_lambda_name         = "rotation-test"
    rotation_schedule_expression = "rate(12 hours)"
    password_rotation_period     = 37
    rotation_duration            = "2h"
    rotate_immediately           = true
  }

  assert {
    condition = alltrue([
      for rotation in [aws_secretsmanager_secret_rotation.owner["shared"], aws_secretsmanager_secret_rotation.user["reader"]] :
      rotation.rotation_rules[0].schedule_expression == "rate(12 hours)" &&
      (rotation.rotation_rules[0].automatically_after_days == null || rotation.rotation_rules[0].automatically_after_days == 0) &&
      rotation.rotation_rules[0].duration == "2h" && rotation.rotate_immediately &&
      rotation.rotation_lambda_arn == data.aws_lambda_function.rotation_function[0].arn
    ])
    error_message = "The rate schedule must replace days only, preserving the other settings for both secrets."
  }

}

run "restores_day_rule_after_clearing_schedule" {
  command = plan

  variables {
    rotation_lambda_name         = "rotation-test"
    rotation_schedule_expression = null
    password_rotation_period     = 37
  }

  assert {
    condition = alltrue([
      for rotation in [aws_secretsmanager_secret_rotation.owner["shared"], aws_secretsmanager_secret_rotation.user["reader"]] :
      rotation.rotation_rules[0].automatically_after_days == 37 &&
      (rotation.rotation_rules[0].schedule_expression == null || rotation.rotation_rules[0].schedule_expression == "")
    ])
    error_message = "Clearing the schedule must restore the caller's original days for both secrets."
  }

}

run "no_lambda_empty_collections_rejects_schedule" {
  command = plan

  variables {
    rotation_schedule_expression = "rate(1 day)"
    databases                    = {}
    users                        = {}
  }

  expect_failures = [data.aws_lambda_function.rotation_function]
}

run "no_lambda_eligible_secrets_rejects_schedule" {
  command = plan

  variables {
    rotation_schedule_expression = "rate(1 day)"
  }

  expect_failures = [data.aws_lambda_function.rotation_function]
}

run "blank_lambda_rejects_schedule" {
  command = plan

  variables {
    rotation_schedule_expression = "rate(1 day)"
    rotation_lambda_name         = " "
    databases                    = {}
    users                        = {}
  }

  expect_failures = [data.aws_lambda_function.rotation_function]
}

run "null_lambda_rejects_schedule" {
  command = plan

  variables {
    rotation_schedule_expression = "rate(1 day)"
    rotation_lambda_name         = null
    databases                    = {}
    users                        = {}
  }

  expect_failures = [data.aws_lambda_function.rotation_function]
}

run "rejects_invalid_name" {
  command = plan

  variables {
    rotation_lambda_name         = "rotation-test"
    rotation_schedule_expression = "daily"
  }

  expect_failures = [var.rotation_schedule_expression]
}

run "rejects_empty_cron" {
  command = plan

  variables {
    rotation_lambda_name         = "rotation-test"
    rotation_schedule_expression = "cron()"
  }

  expect_failures = [var.rotation_schedule_expression]
}

run "rejects_invalid_rate_unit" {
  command = plan

  variables {
    rotation_lambda_name         = "rotation-test"
    rotation_schedule_expression = "rate(1 week)"
  }

  expect_failures = [var.rotation_schedule_expression]
}

run "blank_schedule_without_lambda_is_omitted" {
  command = plan

  variables {
    rotation_schedule_expression = " "
    databases                    = {}
    users                        = {}
  }

  assert {
    condition     = length(data.aws_lambda_function.rotation_function) == 0
    error_message = "Whitespace-only input must not activate the schedule or require a Lambda."
  }
}

run "schedule_does_not_enroll_passwordless_accounts" {
  command = plan

  variables {
    rotation_lambda_name         = "rotation-test"
    rotation_schedule_expression = "rate(1 day)"
    databases = {
      shared = { name = "appdb", create_owner = true }
      iam = {
        name         = "iamdb"
        create_owner = true
        auth_plugin  = "AWSAuthenticationPlugin"
      }
    }
    users = {
      reader = { name = "app_reader", grant = "readonly", db_ref = "shared" }
      iam = {
        name        = "iam_user"
        grant       = "readonly"
        db_ref      = "shared"
        auth_plugin = "AWSAuthenticationPlugin"
      }
    }
  }

  assert {
    condition = (
      keys(aws_secretsmanager_secret_rotation.owner) == ["shared"] &&
      keys(aws_secretsmanager_secret_rotation.user) == ["reader"] &&
      keys(random_password.owner_initial) == ["shared"] &&
      keys(random_password.user_initial) == ["reader"]
    )
    error_message = "Only password-managed accounts should receive an initial password and scheduled rotation."
  }
}
