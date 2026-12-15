##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

locals {
  rotation_schedule_expression = trimspace(var.rotation_schedule_expression) != "" ? trimspace(var.rotation_schedule_expression) : null

  normalized_owner_list = {
    for key, db in var.databases : key => replace(local.owner_list[key], "_", "-") if try(db.create_owner, false)
  }
  owner_name_list = {
    for key, db in var.databases : key => format("%s/%s/%s/%s/%s-rds-credentials",
      local.secret_store_path,
      local.psql.engine,
      local.psql.server_name,
      replace(db.name, "_", "-"),
      local.normalized_owner_list[key]
    )
    if try(db.create_owner, false)
  }
  # Effective Secrets Manager settings for each owner secret: per-database
  # `secret` block wins, otherwise the module-wide secrets_* variables apply.
  owner_secret_settings = {
    for key, db in var.databases : key => {
      recovery_window = try(db.secret.recovery_window, null) != null ? db.secret.recovery_window : var.secrets_recovery_window
      replica_region  = try(db.secret.replica.region, null) != null ? db.secret.replica.region : var.secrets_replica_region
      replica_kms_key_id = (try(db.secret.replica.kms_key_id, null) != null ?
        db.secret.replica.kms_key_id : var.secrets_replica_kms_key_id
      )
    }
    if try(db.create_owner, false)
  }
}
# # Secrets saving
data "aws_lambda_function" "rotation_function" {
  # Instantiate the lookup to report an invalid opt-in even when there are no secrets.
  count         = var.rotation_lambda_name != "" ? 1 : local.rotation_schedule_expression != null ? 1 : 0
  function_name = var.rotation_lambda_name

  lifecycle {
    precondition {
      condition     = local.rotation_schedule_expression == null || try(trimspace(var.rotation_lambda_name), "") != ""
      error_message = "rotation_schedule_expression requires a non-blank rotation_lambda_name."
    }
  }
}

data "aws_caller_identity" "current" {}

import {
  for_each = {
    for key, db in var.databases : key => db if try(db.create_owner, false) && try(db.import, false)
  }
  to = aws_secretsmanager_secret.owner[each.key]
  id = "arn:aws:secretsmanager:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:secret:${local.owner_name_list[each.key]}"
}

## DB OWNER
resource "aws_secretsmanager_secret" "owner" {
  for_each = {
    for key, db in var.databases : key => db if try(db.create_owner, false)
  }
  name                    = local.owner_name_list[each.key]
  description             = "RDS Owner credentials - ${local.owner_list[each.key]} - ${local.psql.engine} - ${local.psql.server_name} - ${try(var.databases[each.key].create, true) == true ? local.database_names[each.key] : var.databases[each.key].name}"
  kms_key_id              = var.secrets_kms_key_id
  recovery_window_in_days = local.owner_secret_settings[each.key].recovery_window
  dynamic "replica" {
    for_each = local.owner_secret_settings[each.key].replica_region != null ? [local.owner_secret_settings[each.key]] : []
    content {
      kms_key_id = replica.value.replica_kms_key_id
      region     = replica.value.replica_region
    }
  }
  tags = merge(local.all_tags, {
    "rds-username"        = local.owner_list[each.key]
    "rds-datatabase-name" = try(var.databases[each.key].create, true) == true ? local.database_names[each.key] : var.databases[each.key].name
    "rds-server-name"     = local.psql.server_name
  })
}

resource "aws_secretsmanager_secret_version" "owner" {
  for_each = {
    for key, db in var.databases : key => db if try(db.create_owner, false) && var.rotation_lambda_name == ""
  }
  secret_id = aws_secretsmanager_secret.owner[each.key].id
  # `password` is merged in rather than declared inline: an owner whose auth_plugin
  # authenticates without one has no password to store, and the payload carries connection
  # metadata only.
  secret_string = jsonencode(merge(local.owner_stored_passwords[each.key], {
    username = local.owner_list[each.key]
    host = local.hoop_connect ? (
      try(var.hoop.cluster, false) ? data.aws_rds_cluster.hoop_db_server[0].endpoint :
      data.aws_db_instance.hoop_db_server[0].address
    ) : local.psql.host
    port = local.hoop_connect ? (
      try(var.hoop.cluster, false) ? data.aws_rds_cluster.hoop_db_server[0].port :
      data.aws_db_instance.hoop_db_server[0].port
    ) : local.psql.port
    dbname = try(var.databases[each.key].create, true) == true ? local.database_names[each.key] : var.databases[each.key].name
    engine = local.psql.engine
  }))
}

data "aws_secretsmanager_secrets" "owner" {
  for_each = {
    for key, db in var.databases : key => db if try(db.create_owner, false) && var.rotation_lambda_name != ""
  }
  filter {
    name = "name"
    values = [
      local.owner_name_list[each.key]
    ]
  }
}

data "aws_secretsmanager_secret_versions" "owner_rotated" {
  for_each = {
  for key, db in var.databases : key => db if try(db.create_owner, false) && var.rotation_lambda_name != "" && length(try(data.aws_secretsmanager_secrets.owner[key].names, [])) > 0 }
  secret_id          = local.owner_name_list[each.key]
  include_deprecated = true
}

data "aws_secretsmanager_secret_version" "owner_rotated" {
  for_each = {
    for key, db in var.databases : key => db if try(db.create_owner, false) && var.rotation_lambda_name != "" && length(try(data.aws_secretsmanager_secrets.owner[key].names, [])) > 0 && length(try(data.aws_secretsmanager_secret_versions.owner_rotated[key].versions, [])) > 0
  }
  secret_id = local.owner_name_list[each.key]
}


resource "aws_secretsmanager_secret_version" "owner_rotated" {
  for_each = {
    for key, db in var.databases : key => db if try(db.create_owner, false) && var.rotation_lambda_name != ""
  }
  secret_id = aws_secretsmanager_secret.owner[each.key].id
  # A suppressed owner has no seed password and never enters rotation, so its first and only
  # version carries the connection metadata alone.
  secret_string = jsonencode(merge(local.owner_password_suppressed[each.key] ? {} : {
    password = local.owner_rotated_passwords[each.key]
    }, {
    username = local.owner_list[each.key]
    host = local.hoop_connect ? (
      try(var.hoop.cluster, false) ? data.aws_rds_cluster.hoop_db_server[0].endpoint :
      data.aws_db_instance.hoop_db_server[0].address
    ) : local.psql.host
    port = local.hoop_connect ? (
      try(var.hoop.cluster, false) ? data.aws_rds_cluster.hoop_db_server[0].port :
      data.aws_db_instance.hoop_db_server[0].port
    ) : local.psql.port
    dbname = try(var.databases[each.key].create, true) == true ? local.database_names[each.key] : var.databases[each.key].name
    engine = local.psql.engine
  }))
  lifecycle {
    ignore_changes = [
      secret_string
    ]
  }
}

# Owners that authenticate without a stored password are simply left out of rotation, so a
# `databases` map may freely mix them with owners whose passwords the lambda rotates.
resource "aws_secretsmanager_secret_rotation" "owner" {
  for_each            = local.owner_rotation_managed
  secret_id           = aws_secretsmanager_secret.owner[each.key].arn
  rotation_lambda_arn = data.aws_lambda_function.rotation_function[0].arn
  rotate_immediately  = var.rotate_immediately
  rotation_rules {
    automatically_after_days = local.rotation_schedule_expression == null ? var.password_rotation_period : null
    schedule_expression      = local.rotation_schedule_expression
    duration                 = var.rotation_duration
  }
  depends_on = [
    aws_secretsmanager_secret_version.owner_rotated
  ]
}