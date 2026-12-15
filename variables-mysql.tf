##
# (c) 2021-2026
#     Cloud Ops Works LLC - https://cloudops.works/
#     Find us on:
#       GitHub: https://github.com/cloudopsworks
#       WebSite: https://cloudops.works
#     Distributed Under Apache v2.0 License
#

## Users definition - YAML format
# users:
#   <user_ref>:
#     name: "user_name"          # (Required) The name of the user to be created.
#     grant: "readwrite"         # (Required) Grant type for the user. Possible values: owner, readwrite, readonly.
#     db_ref: "db_ref"           # (Optional) Reference to the database this user is associated with. Defaults to server's default dbname.
#     database_name: "dbname"    # (Optional) Explicit name of the database this user is associated with. Defaults to server's default dbname.
#     host: "%"                  # (Optional) The source host for the user. Defaults to "%".
#     tls_option: "NONE"         # (Optional) The TLS option for the user. Defaults to "NONE".
#     import: false              # (Optional) Whether to import the user and its Secrets Manager secret if they already exist. Defaults to false.
#     auth_plugin: "caching_sha2_password" # (Optional) Authentication plugin for the account. Common values: mysql_native_password,
#                                #            caching_sha2_password, sha256_password, AWSAuthenticationPlugin (RDS/Aurora IAM auth).
#                                #            Defaults to the server default.
#                                #            Plugins that authenticate without a stored password - AWSAuthenticationPlugin,
#                                #            auth_socket, authentication_kerberos, authentication_ldap_sasl,
#                                #            authentication_ldap_simple, authentication_pam, authentication_webauthn,
#                                #            authentication_windows, mysql_no_login, gssapi, named_pipe, pam, unix_socket, aad_auth -
#                                #            suppress password generation. The Secrets Manager secret is still created and holds the
#                                #            connection metadata, but carries no `password` key and no password-bearing
#                                #            connection_string. Such a user cannot be combined with rotation_lambda_name.
#     auth_string: "*2470C0..."  # (Optional) Already-hashed authentication string for auth_plugin. Supplying it also suppresses
#                                #            password generation and storage. Alias of auth_string_hashed. Defaults to null.
#     auth_string_hashed: "*24..." # (Optional) Same as auth_string; read only when auth_string is absent. Defaults to null.
#     max_user_connections: 0    # (Optional) Maximum simultaneous connections for the account. 0 means unlimited.
#                                #            Defaults to the server default.
#     max_statement_time: 0      # (Optional) Maximum statement execution time in seconds. 0 means unlimited.
#                                #            MariaDB 10.1.1+ only, not MySQL. Defaults to the server default.
#     connection_string_type: "jdbc" # (Optional) Emit a ready-to-use connection string in the secret payload.
#                                #            Possible values: jdbc, jdbc_plain, dotnet, odbc, gomysql. Defaults to "" (no connection string).
#     secret:                    # (Optional) Per-user AWS Secrets Manager overrides. Defaults to {} (module-wide secrets_* variables apply).
#       recovery_window: 30      # (Optional) Recovery window in days before permanent deletion. Possible values: 0 (delete immediately) or 7-30.
#                                #            Defaults to var.secrets_recovery_window.
#       replica:                 # (Optional) Cross-region replica for this secret. Defaults to {} (replica created only if a region resolves).
#         region: "us-west-2"    # (Optional) Region to replicate the secret into. Defaults to var.secrets_replica_region.
#         kms_key_id: "alias/k"  # (Optional) KMS key in the replica region, ARN or alias. Defaults to var.secrets_replica_kms_key_id,
#                                #            or the AWS managed key when both are null.
#     hoop:                      # (Optional) Per-user Hoop settings.
#       access_control: ["group"] # (Optional) Access control groups merged with hoop.access_control. Defaults to [].
variable "users" {
  description = "Users and user attributes - see docs for example"
  type        = any
  default     = {}
}

## Roles definition - YAML format
# roles:
#   <role_ref>:
#     name: "role_name"          # (Required) The name of the role to be created.
#     db_ref: "db_ref"           # (Optional) Reference to the database this role is associated with.
#     database_name: "dbname"    # (Optional) Explicit name of the database this role is associated with. Defaults to "*".
#     table_name: "*"            # (Optional) Name of the table this role is associated with. Defaults to "*".
#     grant_option: false        # (Optional) If the role has grant option. Defaults to false.
#     grants:                    # (Optional) List of grants for the role. Defaults to ["ALL PRIVILEGES"].
#       - "SELECT"
#       - "INSERT"
#     import: false              # (Optional) Whether to import the role if it already exists. Defaults to false.
variable "roles" {
  description = "Roles and role attributes - see docs for example"
  type        = any
  default     = {}
}

## Databases definition - YAML format
# databases:
#   <db_ref>:
#     name: "database_name"      # (Required) The name of the database to be created.
#     create: true               # (Optional) Whether to create the database. Defaults to true.
#     create_owner: false        # (Optional) Whether to create a dedicated owner user for this database. Defaults to false.
#     owner: "owner_name"        # (Optional) Name of the owner of the database. Defaults to <db_name>_ow.
#     default_character_set: "utf8mb4" # (Optional) Character set of the database. Defaults to "utf8mb4".
#     default_collation: "utf8mb4_general_ci" # (Optional) Collation of the database. Defaults to "utf8mb4_general_ci".
#     host: "%"                  # (Optional) The source host for the owner user. Defaults to "%".
#     tls_option: "NONE"         # (Optional) The TLS option for the owner user. Defaults to "NONE".
#     auth_plugin: "caching_sha2_password" # (Optional) Authentication plugin for the owner account. Same values and same
#                                #            password-suppression behaviour as users.<user_ref>.auth_plugin above.
#                                #            Defaults to the server default.
#     auth_string: "*2470C0..."  # (Optional) Already-hashed authentication string for the owner account's auth_plugin.
#                                #            Also suppresses password generation and storage. Defaults to null.
#     auth_string_hashed: "*24..." # (Optional) Same as auth_string; read only when auth_string is absent. Defaults to null.
#     max_user_connections: 0    # (Optional) Maximum simultaneous connections for the owner account. 0 means unlimited.
#                                #            Defaults to the server default.
#     max_statement_time: 0      # (Optional) Maximum statement execution time in seconds for the owner account. 0 means
#                                #            unlimited. MariaDB 10.1.1+ only, not MySQL. Defaults to the server default.
#     import: false              # (Optional) Whether to import the database, its owner user and the owner Secrets Manager secret
#                                #            if they already exist. Defaults to false.
#     secret:                    # (Optional) Per-database AWS Secrets Manager overrides for the owner secret. Only used when
#                                #            create_owner is true. Defaults to {} (module-wide secrets_* variables apply).
#       recovery_window: 30      # (Optional) Recovery window in days before permanent deletion. Possible values: 0 (delete immediately) or 7-30.
#                                #            Defaults to var.secrets_recovery_window.
#       replica:                 # (Optional) Cross-region replica for this secret. Defaults to {} (replica created only if a region resolves).
#         region: "us-west-2"    # (Optional) Region to replicate the secret into. Defaults to var.secrets_replica_region.
#         kms_key_id: "alias/k"  # (Optional) KMS key in the replica region, ARN or alias. Defaults to var.secrets_replica_kms_key_id,
#                                #            or the AWS managed key when both are null.
variable "databases" {
  description = "Databases and database attributes - see docs for example"
  type        = any
  default     = {}
}

## Hoop attributes - YAML format
# hoop:
#   enabled: false              # (Optional) Whether Hoop is enabled. Defaults to false.
#   agent_id: "agent-uuid"      # (Required if enabled is true) UUID of the Hoop agent.
#   community: true             # (Optional) Use community secret prefix (_aws:) vs enterprise (_envs/aws#); default: true
#   import: false               # (Optional) Import existing Hoop connection; default: false
#   tags: {key: "value"}        # (Optional) Tags map for Hoop connection.
#   access_control: ["group"]   # (Optional) Access control groups for Hoop connection.
#   engine: "mysql"             # (Optional) Database engine for Hoop. Defaults to "mysql".
#   server_name: "server"       # (Required if connection_name is set) RDS instance or Aurora cluster identifier used to resolve the endpoint.
#   cluster: false              # (Optional) Whether the server is an Aurora cluster. Defaults to false.
#   connection_name: "conn"     # (Optional) Existing Hoop connection name used to open a local tunnel for the MySQL provider. Defaults to "" (no tunnel).
#   db_name: "mysql"            # (Required if connection_name is set) Database name used by the MySQL provider through the tunnel.
#   port: 3306                  # (Optional) Local tunnel port. Defaults to 3306.
#   username: "localuser"       # (Optional) Username for local tunnel. Defaults to "noop".
#   password: "localpass"       # (Optional) Password for local tunnel. Defaults to "noop".
variable "hoop" {
  description = "Hoop attributes - see docs for example"
  type        = any
  default     = {}
}

## RDS attributes - YAML format
# rds:
#   enabled: false              # (Optional) Whether RDS integration is enabled. Defaults to false.
#   name: "rds-instance-id"     # (Optional) RDS instance or cluster identifier.
#   secret_name: "secret-name"  # (Optional) AWS Secrets Manager secret name for credentials.
#   cluster: false              # (Optional) Whether the RDS is an Aurora cluster. Defaults to false.
#   from_secret: false          # (Optional) Read connection details from secret. Defaults to false.
#   server_name: "logical-name" # (Optional) Override logical server name.
variable "rds" {
  description = "RDS attributes - see docs for example"
  type        = any
  default     = {}
}

## Direct connection attributes - YAML format
# direct:
#   secret_name: "secret-name"  # (Optional) AWS Secrets Manager secret name for direct connection.
variable "direct" {
  description = "Direct connection attributes - see docs for example"
  type        = any
  default     = {}
}

# password_rotation_period: 90    # (Optional) Password rotation period in days. Defaults to 90.
variable "password_rotation_period" {
  description = "Password rotation period in days"
  type        = number
  default     = 90
}


# secrets_kms_key_id: "alias/key" # (Optional) KMS Key ID to encrypt secrets. Defaults to null.
variable "secrets_kms_key_id" {
  description = "(optional) KMS Key ID to use to encrypt data in this secret, can be ARN or KMS Alias"
  type        = string
  default     = null
}

# rotation_lambda_name: "name"   # (Optional) Name of the lambda for password rotation. Defaults to "".
variable "rotation_lambda_name" {
  description = "Name of the lambda function to rotate the password"
  type        = string
  default     = ""
}

# rotation_schedule_expression: "" # (Optional) Shared AWS Secrets Manager cron() or rate() schedule; default: "" (keep the day interval).
variable "rotation_schedule_expression" {
  description = "Optional shared AWS Secrets Manager cron() or rate() schedule. Requires rotation_lambda_name. Defaults to empty, retaining password_rotation_period."
  type        = string
  default     = ""
  nullable    = false

  validation {
    condition = trimspace(var.rotation_schedule_expression) == "" || can(regex(
      "^(cron\\(0[[:space:]]+([^[:space:]()]+[[:space:]]+){4}\\*\\)|rate\\([1-9][0-9]*[[:space:]]+(hour|hours|day|days)\\))$",
      trimspace(var.rotation_schedule_expression),
    ))
    error_message = "rotation_schedule_expression must be empty or use AWS Secrets Manager cron(0 hour day-of-month month day-of-week *) or rate(value hours/days) syntax."
  }
}

# rotation_duration: "1h"       # (Optional) Secrets Manager rotation window. Defaults to "1h".
variable "rotation_duration" {
  description = "Secrets Manager rotation window duration"
  type        = string
  default     = "1h"
}

# rotate_immediately: false     # (Optional) Rotate password immediately. Defaults to false.
variable "rotate_immediately" {
  description = "Rotate the password immediately"
  type        = bool
  default     = false
}

# force_reset: false            # (Optional) Force reset the password. Defaults to false.
variable "force_reset" {
  description = "Force Reset the password"
  type        = bool
  default     = false
}

# specials_in_password: true # (Optional) Use special characters (=_-+@~#) in generated passwords. Possible values: true, false. Defaults to true.
variable "specials_in_password" {
  description = "(optional) Use special characters in generated owner/user passwords. When false, generated passwords are alphanumeric only. Defaults to true"
  type        = bool
  default     = true
}

# secrets_recovery_window: 30 # (Optional) Default recovery window in days before a deleted secret is permanently removed.
#                             #            Possible values: 0 (delete immediately, no recovery) or 7-30. Defaults to 30.
#                             #            Overridable per entity with databases.<ref>.secret.recovery_window and users.<ref>.secret.recovery_window.
variable "secrets_recovery_window" {
  description = "(optional) Default recovery window in days before a deleted secret is permanently removed. Use 0 to delete immediately, otherwise 7-30. Defaults to 30"
  type        = number
  default     = 30
  nullable    = false
}

# secrets_replica_region: "us-west-2" # (Optional) Region to replicate every managed secret into. When null no replica is created
#                                     #            unless a per-entity secret.replica.region is set. Defaults to null.
variable "secrets_replica_region" {
  description = "(optional) Region to replicate every managed secret into. When null, no replica is created unless set per entity. Defaults to null"
  type        = string
  default     = null
}

# secrets_replica_kms_key_id: "alias/key" # (Optional) KMS Key ID in the replica region used to encrypt replicated secrets, ARN or alias.
#                                         #            Must live in secrets_replica_region. When null the AWS managed key is used. Defaults to null.
variable "secrets_replica_kms_key_id" {
  description = "(optional) KMS Key ID used to encrypt replicated secrets, can be ARN or KMS Alias. Must reside in the replica region. Defaults to null (AWS managed key)"
  type        = string
  default     = null
}
