terraform {
  required_version = ">= 1.5.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    external = {
      source  = "hashicorp/external"
      version = "~> 2.3"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 2.47.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.7"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id                 = trimspace(var.context_subscription_id)
  resource_provider_registrations = "none"
}

variable "managing_tenant_id" {
  description = "AccuKnox tenant ID (managing tenant of the Lighthouse delegation)."
  type        = string
  default     = "3d64034d-3c3e-4959-b019-f15558be8a4e"
}

variable "accuknox_verification_token" {
  description = "Unique verification token provided by AccuKnox (DO NOT MODIFY)."
  type        = string
  default     = "AK-CNAPP-483217"

  validation {
    condition     = can(regex("^AK-CNAPP-", var.accuknox_verification_token))
    error_message = "accuknox_verification_token must start with 'AK-CNAPP-'."
  }
}

variable "authorizations" {
  description = "AccuKnox principals and the roles delegated to them on every onboarded subscription."
  type = list(object({
    principal_id                  = string
    principal_display_name        = string
    role_definition_id            = string
    delegated_role_definition_ids = optional(list(string))
  }))
  default = [
    {
      principal_id           = "47e2ce34-c78d-4aaf-8f5f-300ec63c907f" # AccuKnox app registration
      principal_display_name = "AccuKnox CSPM Reader"
      role_definition_id     = "acdd72a7-3385-48ef-bd42-f606fba81ae7" # Reader
    },
    {
      principal_id           = "cc2d4923-7605-4505-82e2-5235216d03fc"
      principal_display_name = "AccuKnox Scanner"
      role_definition_id     = "acdd72a7-3385-48ef-bd42-f606fba81ae7" # Reader
    }
  ]
}

variable "offer_name" {
  description = "Lighthouse offer name (shown under Subscriptions > Service providers)."
  type        = string
  default     = "AccuKnox Delegation for CSPM Scanning"
}

variable "offer_description" {
  description = "Lighthouse offer description."
  type        = string
  default     = "Delegated read-only access via Lighthouse"
}

variable "context_subscription_id" {
  description = "Subscription ID (GUID) in which the shared Lighthouse definition is created. Any subscription of the tenant works; it is also used as the Terraform provider context."
  type        = string
  default     = "e918980b-80af-4890-b827-9ab79b3fac87"

  validation {
    condition     = can(regex("(?i)^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", trimspace(var.context_subscription_id)))
    error_message = "context_subscription_id must be set to a subscription ID (GUID)."
  }
}

variable "management_group_id" {
  description = "Root management group ID (name, e.g. \"my-root-grp\", or the tenant ID for the Tenant Root Group). Required for mode = \"all\" and mode = \"exclude\"; ignored for mode = \"include\"."
  type        = string
  default     = "825a7bf3-be45-47e9-86d5-565d24b0a7fb"

  validation {
    condition     = trimspace(var.management_group_id) == "" || can(regex("(?i)^(/providers/microsoft\\.management/managementgroups/)?[a-z0-9._()-]+$", trimspace(var.management_group_id)))
    error_message = "management_group_id must be a management group name (letters, digits, '-', '_', '.', '(', ')')."
  }
}

variable "mode" {
  description = "Subscription selection mode: \"all\" (everything under management_group_id), \"include\" (only included_management_group_ids + include_extra_subscription_ids) or \"exclude\" (everything under management_group_id except excluded_management_groups, plus include_exception_subscription_ids)."
  type        = string
  default     = "exclude"

  validation {
    condition     = contains(["all", "include", "exclude"], var.mode)
    error_message = "mode must be one of \"all\", \"include\" or \"exclude\"."
  }
}

variable "excluded_subscription_ids" {
  description = "Subscription IDs that must never be onboarded. Applied in every mode after all other rules, so a subscription listed here is skipped even if it is under an included management group or listed in include_extra_subscription_ids / include_exception_subscription_ids. Also excluded from the auto-onboarding policy."
  type        = list(string)
  default     = ["e918980b-80af-4890-b827-9ab79b3fac87"]

  validation {
    condition     = alltrue([for s in var.excluded_subscription_ids : trimspace(s) == "" || can(regex("(?i)^(/subscriptions/)?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", trimspace(s)))])
    error_message = "excluded_subscription_ids entries must be subscription IDs (GUIDs)."
  }
}

variable "included_management_group_ids" {
  description = "INCLUDE mode: management groups to onboard. Every subscription under them (recursively) is onboarded and the auto-onboarding policy is assigned to each of them."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for m in var.included_management_group_ids : trimspace(m) == "" || can(regex("(?i)^(/providers/microsoft\\.management/managementgroups/)?[a-z0-9._()-]+$", trimspace(m)))])
    error_message = "included_management_group_ids entries must be management group names."
  }
}

variable "include_extra_subscription_ids" {
  description = "INCLUDE mode: extra individual subscriptions to onboard that are NOT under included_management_group_ids."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for s in var.include_extra_subscription_ids : trimspace(s) == "" || can(regex("(?i)^(/subscriptions/)?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", trimspace(s)))])
    error_message = "include_extra_subscription_ids entries must be subscription IDs (GUIDs)."
  }
}

variable "excluded_management_groups" {
  description = "EXCLUDE mode: management groups (descendants of management_group_id) whose subscriptions are NOT onboarded (recursively). They are also excluded from the auto-onboarding policy."
  type        = list(string)
  default     = ["mg-gr-2"]

  validation {
    condition     = alltrue([for m in var.excluded_management_groups : trimspace(m) == "" || can(regex("(?i)^(/providers/microsoft\\.management/managementgroups/)?[a-z0-9._()-]+$", trimspace(m)))])
    error_message = "excluded_management_groups entries must be management group names."
  }
}

variable "include_exception_subscription_ids" {
  description = "EXCLUDE mode: subscriptions to onboard anyway even though they sit under an excluded management group."
  type        = list(string)
  default     = ["0efab5d8-c8e0-41e3-9c67-9ec2dff68312"]

  validation {
    condition     = alltrue([for s in var.include_exception_subscription_ids : trimspace(s) == "" || can(regex("(?i)^(/subscriptions/)?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", trimspace(s)))])
    error_message = "include_exception_subscription_ids entries must be subscription IDs (GUIDs)."
  }
}

variable "enable_auto_policy" {
  description = "Create the deployIfNotExists policy (definition, assignment, Owner role for its identity, remediation task) that delegates subscriptions created or moved under the management group(s) in the future. Set to false to onboard only the subscriptions that exist today."
  type        = bool
  default     = true
}

variable "accuknox_app_client_id" {
  description = "Client (application) ID of the AccuKnox enterprise app / service principal in the customer tenant."
  type        = string
  default     = "384d0c6d-8e35-489a-8833-346c5bbf2dbc"

  validation {
    condition     = can(regex("(?i)^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", trimspace(var.accuknox_app_client_id)))
    error_message = "accuknox_app_client_id must be a client ID (GUID)."
  }
}

variable "register_resource_providers" {
  description = "Check Microsoft.ManagedServices and Microsoft.PolicyInsights in the context subscription and every onboarded subscription (\"az provider show\" at plan time) and register only the ones that are not registered yet (\"az provider register --wait\" at apply time); already-registered providers are skipped. Set to false if the Azure CLI is not available."
  type        = bool
  default     = true
}

variable "skip_inactive_subscriptions" {
  description = "Skip subscriptions whose state is Disabled, Warned or Deleted (delegations cannot be created in them). Skipped subscriptions are listed in the skipped_inactive_subscriptions output."
  type        = bool
  default     = true
}

variable "policy_definition_name" {
  description = "Name of the custom policy definition."
  type        = string
  default     = "Enable-Azure-Lighthouse-AccuKnox"
}

variable "policy_assignment_name" {
  description = "Name of the policy assignment (1-24 characters, unique per management group)."
  type        = string
  default     = "lh-enf"

  validation {
    condition     = length(var.policy_assignment_name) >= 1 && length(var.policy_assignment_name) <= 24
    error_message = "policy_assignment_name must be 1-24 characters."
  }
}

variable "policy_assignment_location" {
  description = "Azure region for the policy assignment's managed identity."
  type        = string
  default     = "eastus"
}

variable "deployment_location" {
  description = "Azure region used for the subscription-level deployments the policy performs."
  type        = string
  default     = "eastus"
}

variable "enable_deny_alerts" {
  description = "Deploy tenant-scoped Azure Policy deny alert collection for every onboarded subscription."
  type        = bool
  default     = true
}

variable "deny_alert_function_plan_sku" {
  description = "Azure Functions hosting SKU for the deny-alert forwarder: Y1 (legacy consumption), B1 (dedicated Basic) or EP1 (Elastic Premium). B1 and EP1 incur continuous plan charges."
  type        = string
  default     = "Y1"

  validation {
    condition     = contains(["Y1", "B1", "EP1"], upper(trimspace(var.deny_alert_function_plan_sku)))
    error_message = "deny_alert_function_plan_sku must be one of Y1, B1 or EP1."
  }
}

variable "accuknox_tenant_id" {
  description = "AccuKnox SaaS tenant ID included in Azure deny alert payloads. Required when enable_deny_alerts is true."
  type        = string
  default     = ""

  validation {
    condition     = !var.enable_deny_alerts || trimspace(var.accuknox_tenant_id) != ""
    error_message = "accuknox_tenant_id must be set when enable_deny_alerts is true."
  }
}

variable "accuknox_environment" {
  description = "AccuKnox SaaS environment used to select the default Azure alerts webhook."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "stage", "demo", "prod"], lower(trimspace(var.accuknox_environment)))
    error_message = "accuknox_environment must be one of dev, stage, demo or prod."
  }
}

variable "azure_alerts_webhook_url" {
  description = "Optional Azure alerts webhook override. Leave empty to use the endpoint selected by accuknox_environment."
  type        = string
  default     = ""

  validation {
    condition     = trimspace(var.azure_alerts_webhook_url) == "" || can(regex("^https://", trimspace(var.azure_alerts_webhook_url)))
    error_message = "azure_alerts_webhook_url must be empty or an HTTPS URL."
  }
}

variable "deny_alert_resource_group_name" {
  description = "Resource group created in the context subscription for Azure Policy deny alert infrastructure."
  type        = string
  default     = "accuknox-policy-alerts"
}

locals {
  context_subscription_id = lower(trimspace(var.context_subscription_id))

  root_management_group_id = trimspace(var.management_group_id) == "" ? "" : element(reverse(split("/", trimspace(var.management_group_id))), 0)

  included_management_group_ids = toset([
    for m in var.included_management_group_ids : element(reverse(split("/", trimspace(m))), 0) if trimspace(m) != ""
  ])

  excluded_management_group_ids = toset([
    for m in var.excluded_management_groups : element(reverse(split("/", trimspace(m))), 0) if trimspace(m) != ""
  ])

  excluded_subscription_ids = toset([
    for s in var.excluded_subscription_ids : lower(element(reverse(split("/", trimspace(s))), 0)) if trimspace(s) != ""
  ])

  include_extra_subscription_ids = toset([
    for s in var.include_extra_subscription_ids : lower(element(reverse(split("/", trimspace(s))), 0)) if trimspace(s) != ""
  ])

  include_exception_subscription_ids = toset([
    for s in var.include_exception_subscription_ids : lower(element(reverse(split("/", trimspace(s))), 0)) if trimspace(s) != ""
  ])

  uses_root_management_group = contains(["all", "exclude"], var.mode)

  alerts_webhook_by_environment = {
    dev   = "https://cwpp.dev.accuknox.com/azure/alerts"
    stage = "https://cwpp.stage.accuknox.com/azure/alerts"
    demo  = "https://cwpp.demo.accuknox.com/azure/alerts"
    prod  = "https://cwpp.prod.accuknox.com/azure/alerts"
  }

  effective_azure_alerts_webhook_url = trimspace(var.azure_alerts_webhook_url) != "" ? trimspace(var.azure_alerts_webhook_url) : local.alerts_webhook_by_environment[lower(trimspace(var.accuknox_environment))]
  deny_alert_name_suffix             = substr(sha1("${local.context_subscription_id}:${trimspace(var.accuknox_tenant_id)}"), 0, 10)
  deny_alert_storage_name            = "akpa${substr(sha1("${local.context_subscription_id}:${trimspace(var.accuknox_tenant_id)}:storage"), 0, 20)}"
  deny_alert_eventhub_namespace_name = "accuknox-policy-alerts-${local.deny_alert_name_suffix}"
  deny_alert_function_name           = "accuknox-policy-alerts-${local.deny_alert_name_suffix}"
}

resource "terraform_data" "input_validation" {
  lifecycle {
    precondition {
      condition     = var.mode != "include" || length(local.included_management_group_ids) + length(local.include_extra_subscription_ids) > 0
      error_message = "mode = \"include\" requires at least one entry in included_management_group_ids or include_extra_subscription_ids."
    }

    precondition {
      condition     = var.mode == "include" || (length(local.included_management_group_ids) == 0 && length(local.include_extra_subscription_ids) == 0)
      error_message = "included_management_group_ids and include_extra_subscription_ids are only used when mode = \"include\" - clear them or change mode."
    }

    precondition {
      condition     = var.mode == "exclude" || (length(local.excluded_management_group_ids) == 0 && length(local.include_exception_subscription_ids) == 0)
      error_message = "excluded_management_groups and include_exception_subscription_ids are only used when mode = \"exclude\" - clear them or change mode."
    }

    precondition {
      condition     = !contains([for m in local.excluded_management_group_ids : lower(m)], lower(local.root_management_group_id))
      error_message = "management_group_id itself cannot be listed in excluded_management_groups."
    }
  }
}

data "azurerm_management_group" "root" {
  count = local.uses_root_management_group ? 1 : 0
  name  = local.root_management_group_id

  lifecycle {
    precondition {
      condition     = local.root_management_group_id != ""
      error_message = "management_group_id must be set when mode = \"all\" or mode = \"exclude\"."
    }
  }
}

data "azurerm_management_group" "included" {
  for_each = var.mode == "include" ? local.included_management_group_ids : toset([])
  name     = each.value
}

data "azurerm_management_group" "excluded" {
  for_each = var.mode == "exclude" ? local.excluded_management_group_ids : toset([])
  name     = each.value

  lifecycle {
    precondition {
      condition     = contains(local.root_descendant_management_group_ids, lower(each.value))
      error_message = "excluded_management_groups entry \"${each.value}\" is not a descendant of management_group_id \"${local.root_management_group_id}\"."
    }
  }
}

# Subscription states (Enabled / Warned / PastDue / Disabled / Deleted) of every
# subscription visible to the deploying identity.
data "azurerm_subscriptions" "visible" {
  count = var.skip_inactive_subscriptions ? 1 : 0
}


locals {
  root_descendant_management_group_ids = [
    for id in try(data.azurerm_management_group.root[0].all_management_group_ids, []) :
    lower(element(reverse(split("/", id)), 0))
  ]

  root_subscription_ids = toset([
    for s in try(data.azurerm_management_group.root[0].all_subscription_ids, []) : lower(s)
  ])

  included_mg_subscription_ids = toset(flatten([
    for mg in data.azurerm_management_group.included : try([for s in mg.all_subscription_ids : lower(s)], [])
  ]))

  excluded_mg_subscription_ids = toset(flatten([
    for mg in data.azurerm_management_group.excluded : try([for s in mg.all_subscription_ids : lower(s)], [])
  ]))

  candidate_subscription_ids = (
    var.mode == "all" ? local.root_subscription_ids :
    var.mode == "include" ? setunion(local.included_mg_subscription_ids, local.include_extra_subscription_ids) :
    setunion(setsubtract(local.root_subscription_ids, local.excluded_mg_subscription_ids), local.include_exception_subscription_ids)
  )

  selected_subscription_ids = setsubtract(local.candidate_subscription_ids, local.excluded_subscription_ids)

  inactive_subscription_states = ["Disabled", "Warned", "Deleted"]

  subscription_states = {
    for s in try(data.azurerm_subscriptions.visible[0].subscriptions, []) : lower(s.subscription_id) => s.state
  }

  skipped_inactive_subscriptions = {
    for id in local.selected_subscription_ids : id => local.subscription_states[id]
    if contains(local.inactive_subscription_states, lookup(local.subscription_states, id, "Enabled"))
  }

  target_subscription_ids = setsubtract(local.selected_subscription_ids, keys(local.skipped_inactive_subscriptions))

  policy_scope_management_group_ids = !var.enable_auto_policy ? toset([]) : (
    var.mode == "include" ? local.included_management_group_ids : toset([local.root_management_group_id])
  )

  policy_not_scopes = concat(
    var.mode == "exclude" ? [for m in sort(tolist(local.excluded_management_group_ids)) : "/providers/Microsoft.Management/managementGroups/${m}"] : [],
    [for s in sort(tolist(local.excluded_subscription_ids)) : "/subscriptions/${s}"],
  )

  owner_role_definition_id = "/providers/Microsoft.Authorization/roleDefinitions/8e3af657-a8ff-443c-a75c-2fe8c4bcb635"

  base_resource_provider_namespaces  = ["Microsoft.ManagedServices", "Microsoft.PolicyInsights"]
  resource_provider_subscription_ids = var.register_resource_providers ? setunion(local.target_subscription_ids, [local.context_subscription_id]) : toset([])
  alert_monitor_subscription_ids     = var.register_resource_providers && var.enable_deny_alerts ? setunion(local.target_subscription_ids, [local.context_subscription_id]) : toset([])
  alert_host_subscription_ids        = var.register_resource_providers && var.enable_deny_alerts ? toset([local.context_subscription_id]) : toset([])
}

#######################################################################################
# Azure Policy deny alerts
#######################################################################################

resource "azurerm_resource_group" "deny_alerts" {
  count = var.enable_deny_alerts ? 1 : 0

  name     = var.deny_alert_resource_group_name
  location = var.deployment_location

  depends_on = [terraform_data.resource_provider_registration]
}

resource "azurerm_storage_account" "deny_alerts" {
  count = var.enable_deny_alerts ? 1 : 0

  name                     = local.deny_alert_storage_name
  resource_group_name      = azurerm_resource_group.deny_alerts[0].name
  location                 = azurerm_resource_group.deny_alerts[0].location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
}

resource "azurerm_eventhub_namespace" "deny_alerts" {
  count = var.enable_deny_alerts ? 1 : 0

  name                = local.deny_alert_eventhub_namespace_name
  resource_group_name = azurerm_resource_group.deny_alerts[0].name
  location            = azurerm_resource_group.deny_alerts[0].location
  sku                 = "Standard"
  capacity            = 1
  minimum_tls_version = "1.2"
}

resource "azurerm_eventhub" "deny_alerts" {
  count = var.enable_deny_alerts ? 1 : 0

  name              = "azure-policy-deny-alerts"
  namespace_id      = azurerm_eventhub_namespace.deny_alerts[0].id
  partition_count   = 4
  message_retention = 7
}

resource "azurerm_eventhub_consumer_group" "deny_alerts" {
  count = var.enable_deny_alerts ? 1 : 0

  name                = "accuknox-forwarder"
  namespace_name      = azurerm_eventhub_namespace.deny_alerts[0].name
  eventhub_name       = azurerm_eventhub.deny_alerts[0].name
  resource_group_name = azurerm_resource_group.deny_alerts[0].name
}

# Azure Monitor requires an Event Hub authorization rule with Manage, Send and
# Listen permissions when a diagnostic setting is created.
resource "azurerm_eventhub_namespace_authorization_rule" "azure_monitor" {
  count = var.enable_deny_alerts ? 1 : 0

  name                = "azure-monitor-policy-alerts"
  namespace_name      = azurerm_eventhub_namespace.deny_alerts[0].name
  resource_group_name = azurerm_resource_group.deny_alerts[0].name
  listen              = true
  send                = true
  manage              = true
}

resource "azurerm_eventhub_authorization_rule" "forwarder" {
  count = var.enable_deny_alerts ? 1 : 0

  name                = "accuknox-forwarder-listen"
  namespace_name      = azurerm_eventhub_namespace.deny_alerts[0].name
  eventhub_name       = azurerm_eventhub.deny_alerts[0].name
  resource_group_name = azurerm_resource_group.deny_alerts[0].name
  listen              = true
  send                = false
  manage              = false
}

resource "azurerm_service_plan" "deny_alerts" {
  count = var.enable_deny_alerts ? 1 : 0

  name                = "accuknox-policy-alerts"
  resource_group_name = azurerm_resource_group.deny_alerts[0].name
  location            = azurerm_resource_group.deny_alerts[0].location
  os_type             = "Linux"
  sku_name            = upper(trimspace(var.deny_alert_function_plan_sku))
}

data "archive_file" "deny_alert_forwarder" {
  count = var.enable_deny_alerts ? 1 : 0

  type        = "zip"
  output_path = "${path.module}/accuknox-azure-policy-alert-forwarder.zip"

  source {
    filename = "host.json"
    content = jsonencode({
      version = "2.0"
      extensionBundle = {
        id      = "Microsoft.Azure.Functions.ExtensionBundle"
        version = "[4.*, 5.0.0)"
      }
    })
  }

  source {
    filename = "requirements.txt"
    content  = "azure-functions>=1.21,<2\n"
  }

  source {
    filename = "function_app.py"
    content  = <<-PY
      import datetime
      import json
      import logging
      import os
      import urllib.error
      import urllib.request

      import azure.functions as func

      app = func.FunctionApp()


      def _json(value, fallback):
          if value is None:
              return fallback
          if isinstance(value, type(fallback)):
              return value
          if isinstance(value, str):
              try:
                  parsed = json.loads(value)
                  return parsed if isinstance(parsed, type(fallback)) else fallback
              except (TypeError, ValueError):
                  return fallback
          return fallback


      def _first(mapping, *names, default=""):
          if not isinstance(mapping, dict):
              return default
          for name in names:
              value = mapping.get(name)
              if value is not None and value != "":
                  return value
          return default


      def _timestamp(value):
          if isinstance(value, (int, float)):
              return int(value)
          if not value:
              return 0
          try:
              return int(datetime.datetime.fromisoformat(str(value).replace("Z", "+00:00")).timestamp())
          except (TypeError, ValueError):
              return 0


      def _resource_scope(resource_id):
          parts = [part for part in str(resource_id or "").split("/") if part]
          lowered = [part.lower() for part in parts]
          subscription_id = ""
          resource_group = ""
          if "subscriptions" in lowered:
              index = lowered.index("subscriptions")
              if index + 1 < len(parts):
                  subscription_id = parts[index + 1]
          if "resourcegroups" in lowered:
              index = lowered.index("resourcegroups")
              if index + 1 < len(parts):
                  resource_group = parts[index + 1]
          return subscription_id, resource_group


      def _policy_event(record):
          properties = _json(record.get("properties"), {})
          event_properties = _json(_first(properties, "eventProperties", default={}), {})
          details = dict(properties)
          details.update(event_properties)

          category = str(_first(record, "category", default=_first(properties, "eventCategory", default=_first(details, "category")))).lower()
          if category != "policy":
              return None

          result = str(_first(record, "resultType", "status", default=_first(details, "status"))).lower()
          if result not in ("failed", "failure"):
              return None
          if str(_first(details, "isComplianceCheck", default="false")).lower() != "false":
              return None

          policies = _json(_first(details, "policies", default=[]), [])
          deny_policies = [
              policy for policy in policies
              if isinstance(policy, dict)
              and str(policy.get("policyDefinitionEffect", "")).lower() == "deny"
          ]
          if not deny_policies:
              return None

          identity = _json(record.get("identity"), {})
          authorization = _json(identity.get("authorization"), {})
          claims = _json(identity.get("claims"), {})
          correlation_id = str(_first(record, "correlationId", default=_first(details, "correlationId")))
          # Azure's Event Hub export for Policy events does not always include
          # eventDataId or operationId. correlationId is stable when Azure
          # redelivers the same operation and changes when the user retries it,
          # so it provides the required deterministic delivery identity.
          event_data_id = str(_first(record, "eventDataId", default=_first(details, "eventDataId", default=correlation_id)))
          operation_id = str(_first(record, "operationId", default=_first(properties, "operationId", default=_first(details, "operationId", default=correlation_id))))
          resource_id = str(_first(record, "resourceId"))
          inferred_subscription_id, inferred_resource_group = _resource_scope(resource_id)
          caller = _first(record, "caller", default=_first(identity, "caller", "principalId"))
          if not caller:
              caller = _first(
                  claims,
                  "http://schemas.xmlsoap.org/ws/2005/05/identity/claims/upn",
                  "http://schemas.xmlsoap.org/ws/2005/05/identity/claims/name",
                  "http://schemas.microsoft.com/identity/claims/objectidentifier",
                  "oid",
                  "appid",
              )

          return {
              "subscriptionId": str(_first(record, "subscriptionId", default=inferred_subscription_id)),
              "resourceGroup": str(_first(record, "resourceGroupName", default=inferred_resource_group)),
              "caller": str(caller),
              "callerIp": str(_first(record, "callerIpAddress", "callerIp")),
              "timestamp": _timestamp(_first(record, "time", "eventTimestamp", "submissionTimestamp")),
              "eventName": str(_first(record, "operationName", default=_first(properties, "eventName"))),
              "eventSource": "azure-activity-log",
              "message": str(_first(record, "resultDescription", default=_first(details, "statusMessage"))),
              "resourceId": resource_id,
              "correlationId": correlation_id,
              "eventDataId": event_data_id,
              "operationId": operation_id,
              "authorizationAction": str(_first(authorization, "action")),
              "policies": deny_policies,
          }


      def _send(payload):
          request = urllib.request.Request(
              os.environ["WEBHOOK_URL"],
              data=json.dumps(payload, separators=(",", ":")).encode("utf-8"),
              headers={"Content-Type": "application/json"},
              method="POST",
          )
          try:
              with urllib.request.urlopen(request, timeout=15) as response:
                  if response.status < 200 or response.status >= 300:
                      raise RuntimeError(f"Azure alerts webhook returned HTTP {response.status}")
                  logging.info("Forwarded Azure deny alert; webhook_status=%s", response.status)
          except urllib.error.HTTPError as error:
              raise RuntimeError(f"Azure alerts webhook returned HTTP {error.code}") from error


      @app.function_name(name="AzurePolicyDenyForwarder")
      @app.event_hub_message_trigger(
          arg_name="message",
          event_hub_name="%EVENT_HUB_NAME%",
          connection="EVENT_HUB_CONNECTION",
          consumer_group="%EVENT_HUB_CONSUMER_GROUP%",
          cardinality="one",
      )
      def azure_policy_deny_forwarder(message: func.EventHubEvent):
          body = _json(message.get_body().decode("utf-8"), {})
          records = body.get("records", []) if isinstance(body, dict) else []
          if not records and isinstance(body, dict):
              records = [body]

          logging.info("Received Azure Event Hub message; record_count=%s", len(records))

          for record in records:
              normalized = _policy_event(record)
              if normalized is None:
                  logging.warning(
                      "Ignoring non-deny Azure event; category=%s result=%s",
                      record.get("category"),
                      _first(record, "resultType", "status"),
                  )
                  continue
              if not normalized["eventDataId"]:
                  logging.warning("Dropping Azure deny event without eventDataId or correlationId")
                  continue
              logging.info(
                  "Forwarding Azure deny alert; event_id=%s correlation_id=%s policy_count=%s",
                  normalized["eventDataId"],
                  normalized["correlationId"],
                  len(normalized["policies"]),
              )
              _send({
                  "tenant_id": os.environ["ACCUKNOX_TENANT_ID"],
                  "topic": "azurealerts",
                  "component_name": "cloud-governance",
                  "type": "azure-policy-deny",
                  "payload": normalized,
              })
    PY
  }
}

resource "azurerm_linux_function_app" "deny_alerts" {
  count = var.enable_deny_alerts ? 1 : 0

  name                       = local.deny_alert_function_name
  resource_group_name        = azurerm_resource_group.deny_alerts[0].name
  location                   = azurerm_resource_group.deny_alerts[0].location
  service_plan_id            = azurerm_service_plan.deny_alerts[0].id
  storage_account_name       = azurerm_storage_account.deny_alerts[0].name
  storage_account_access_key = azurerm_storage_account.deny_alerts[0].primary_access_key
  https_only                 = true

  site_config {
    minimum_tls_version = "1.2"
    always_on           = upper(trimspace(var.deny_alert_function_plan_sku)) != "Y1"

    application_stack {
      python_version = "3.11"
    }
  }

  app_settings = {
    FUNCTIONS_WORKER_RUNTIME       = "python"
    SCM_DO_BUILD_DURING_DEPLOYMENT = "true"
    ENABLE_ORYX_BUILD              = "true"
    EVENT_HUB_NAME                 = azurerm_eventhub.deny_alerts[0].name
    EVENT_HUB_CONSUMER_GROUP       = azurerm_eventhub_consumer_group.deny_alerts[0].name
    EVENT_HUB_CONNECTION           = azurerm_eventhub_authorization_rule.forwarder[0].primary_connection_string
    ACCUKNOX_TENANT_ID             = trimspace(var.accuknox_tenant_id)
    WEBHOOK_URL                    = local.effective_azure_alerts_webhook_url
  }
}

# Deploy separately from Function App creation. Azure can briefly return 404
# for the new app's publishing endpoint even after the control-plane create
# succeeds, so retry the ZIP deployment until Kudu is ready.
resource "terraform_data" "deny_alert_function_code" {
  count = var.enable_deny_alerts ? 1 : 0

  triggers_replace = [
    azurerm_linux_function_app.deny_alerts[0].id,
    data.archive_file.deny_alert_forwarder[0].output_base64sha256,
  ]

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-c"]
    command     = <<-BASH
      for attempt in $(seq 1 12); do
        if az functionapp deployment source config-zip \
          --subscription "${local.context_subscription_id}" \
          --resource-group "${azurerm_resource_group.deny_alerts[0].name}" \
          --name "${azurerm_linux_function_app.deny_alerts[0].name}" \
          --src "${data.archive_file.deny_alert_forwarder[0].output_path}" \
          --build-remote true \
          --timeout 600 \
          --only-show-errors \
          --output none; then
          exit 0
        fi
        if [ "$attempt" -lt 12 ]; then
          sleep 10
        fi
      done
      echo "Function ZIP deployment failed after 12 attempts" >&2
      exit 1
    BASH
  }
}

resource "azurerm_monitor_diagnostic_setting" "subscription_policy_alerts" {
  for_each = var.enable_deny_alerts ? local.target_subscription_ids : toset([])

  name                           = "accuknox-policy-deny-alerts"
  target_resource_id             = "/subscriptions/${each.value}"
  eventhub_name                  = azurerm_eventhub.deny_alerts[0].name
  eventhub_authorization_rule_id = azurerm_eventhub_namespace_authorization_rule.azure_monitor[0].id

  enabled_log {
    category = "Policy"
  }

  depends_on = [terraform_data.resource_provider_registration]
}

locals {
  monitoring_contributor_role_definition_id    = "/providers/Microsoft.Authorization/roleDefinitions/749f88d5-cbae-40b8-bcfc-e573ddc772fa"
  event_hubs_data_owner_role_definition_id     = "/providers/Microsoft.Authorization/roleDefinitions/f526a384-b230-433a-b45c-95f59c4a2dec"
  deny_alert_policy_scope_management_group_ids = var.enable_deny_alerts && var.enable_auto_policy ? local.policy_scope_management_group_ids : toset([])
}

resource "azurerm_policy_definition" "auto_configure_deny_alerts" {
  for_each = local.deny_alert_policy_scope_management_group_ids

  name                = "Configure-AccuKnox-Policy-Deny-Alerts"
  display_name        = "Configure AccuKnox Azure Policy deny alerts"
  description         = "Configures subscription Activity Log Policy events to stream to the AccuKnox alert Event Hub."
  policy_type         = "Custom"
  mode                = "All"
  management_group_id = "/providers/Microsoft.Management/managementGroups/${each.value}"

  metadata = jsonencode({ category = "Monitoring", version = "1.0.0" })

  parameters = jsonencode({
    eventHubName                = { type = "String" }
    eventHubAuthorizationRuleId = { type = "String" }
  })

  policy_rule = jsonencode({
    if = {
      field  = "type"
      equals = "Microsoft.Resources/subscriptions"
    }
    then = {
      effect = "deployIfNotExists"
      details = {
        type              = "Microsoft.Insights/diagnosticSettings"
        deploymentScope   = "Subscription"
        existenceScope    = "Subscription"
        evaluationDelay   = "AfterProvisioning"
        roleDefinitionIds = [local.monitoring_contributor_role_definition_id]
        existenceCondition = {
          field  = "name"
          equals = "accuknox-policy-deny-alerts"
        }
        deployment = {
          location = var.deployment_location
          properties = {
            mode = "incremental"
            parameters = {
              eventHubName                = { value = "[parameters('eventHubName')]" }
              eventHubAuthorizationRuleId = { value = "[parameters('eventHubAuthorizationRuleId')]" }
            }
            template = {
              "$schema"      = "https://schema.management.azure.com/schemas/2018-05-01/subscriptionDeploymentTemplate.json#"
              contentVersion = "1.0.0.0"
              parameters = {
                eventHubName                = { type = "string" }
                eventHubAuthorizationRuleId = { type = "string" }
              }
              resources = [{
                type       = "Microsoft.Insights/diagnosticSettings"
                apiVersion = "2021-05-01-preview"
                name       = "accuknox-policy-deny-alerts"
                properties = {
                  eventHubName                = "[parameters('eventHubName')]"
                  eventHubAuthorizationRuleId = "[parameters('eventHubAuthorizationRuleId')]"
                  logs = [{
                    category = "Policy"
                    enabled  = true
                  }]
                }
              }]
            }
          }
        }
      }
    }
  })
}

resource "azurerm_management_group_policy_assignment" "auto_configure_deny_alerts" {
  for_each = local.deny_alert_policy_scope_management_group_ids

  name                 = "ak-deny-alerts"
  display_name         = "AccuKnox deny alert onboarding (${each.value})"
  description          = "Automatically configures Policy Activity Log export for subscriptions entering this management group."
  management_group_id  = "/providers/Microsoft.Management/managementGroups/${each.value}"
  policy_definition_id = azurerm_policy_definition.auto_configure_deny_alerts[each.key].id
  location             = var.policy_assignment_location
  enforce              = true
  not_scopes           = local.policy_not_scopes

  identity { type = "SystemAssigned" }

  parameters = jsonencode({
    eventHubName                = { value = azurerm_eventhub.deny_alerts[0].name }
    eventHubAuthorizationRuleId = { value = azurerm_eventhub_namespace_authorization_rule.azure_monitor[0].id }
  })
}

resource "azurerm_role_assignment" "deny_alert_policy_monitoring_contributor" {
  for_each = local.deny_alert_policy_scope_management_group_ids

  scope              = "/providers/Microsoft.Management/managementGroups/${each.value}"
  role_definition_id = local.monitoring_contributor_role_definition_id
  principal_id       = azurerm_management_group_policy_assignment.auto_configure_deny_alerts[each.key].identity[0].principal_id
  principal_type     = "ServicePrincipal"
  description        = "AccuKnox deny alert policy identity"
}

resource "azurerm_role_assignment" "deny_alert_policy_eventhub_access" {
  for_each = local.deny_alert_policy_scope_management_group_ids

  scope                = azurerm_eventhub_namespace.deny_alerts[0].id
  role_definition_name = "Azure Event Hubs Data Owner"
  principal_id         = azurerm_management_group_policy_assignment.auto_configure_deny_alerts[each.key].identity[0].principal_id
  principal_type       = "ServicePrincipal"
  description          = "Allows the deny alert policy deployment to configure the Event Hub destination"
}

resource "terraform_data" "auto_configure_deny_alerts_remediation" {
  for_each = local.deny_alert_policy_scope_management_group_ids

  triggers_replace = [azurerm_management_group_policy_assignment.auto_configure_deny_alerts[each.key].id]

  provisioner "local-exec" {
    command = "az policy remediation create --name \"accuknox-deny-alerts-${formatdate("YYYYMMDD-hhmmss", timestamp())}\" --policy-assignment \"${azurerm_management_group_policy_assignment.auto_configure_deny_alerts[each.key].id}\" --management-group \"${each.value}\" --resource-discovery-mode ExistingNonCompliant"
  }

  depends_on = [
    azurerm_role_assignment.deny_alert_policy_monitoring_contributor,
    azurerm_role_assignment.deny_alert_policy_eventhub_access,
    azurerm_monitor_diagnostic_setting.subscription_policy_alerts,
  ]
}

locals {
  resource_provider_checks = merge(
    {
      for pair in setproduct(local.resource_provider_subscription_ids, local.base_resource_provider_namespaces) :
      "${pair[0]}/${pair[1]}" => { subscription_id = pair[0], namespace = pair[1] }
    },
    {
      for pair in setproduct(local.alert_monitor_subscription_ids, ["Microsoft.Insights"]) :
      "${pair[0]}/${pair[1]}" => { subscription_id = pair[0], namespace = pair[1] }
    },
    {
      for pair in setproduct(local.alert_host_subscription_ids, ["Microsoft.EventHub", "Microsoft.Storage", "Microsoft.Web"]) :
      "${pair[0]}/${pair[1]}" => { subscription_id = pair[0], namespace = pair[1] }
    },
  )
}

data "external" "resource_provider_state" {
  for_each = local.resource_provider_checks

  program = [
    "az", "provider", "show",
    "--namespace", each.value.namespace,
    "--subscription", each.value.subscription_id,
    "--query", "{registrationState: registrationState}",
    "--output", "json",
    "--only-show-errors",
  ]
}

locals {
  resource_provider_actions = {
    for key, check in local.resource_provider_checks : key => merge(check, {
      registration_state = try(data.external.resource_provider_state[key].result.registrationState, "Unknown")
      action             = lower(try(data.external.resource_provider_state[key].result.registrationState, "")) == "registered" ? "skip" : "register"
    })
  }
}

resource "terraform_data" "resource_provider_registration" {
  for_each = local.resource_provider_actions

  input = each.value

  lifecycle {
    ignore_changes = [input]
  }

  provisioner "local-exec" {
    command = (
      self.input.action == "register"
      ? "az provider register --namespace ${self.input.namespace} --subscription \"${self.input.subscription_id}\" --wait"
      : "echo ${self.input.namespace} is already registered in subscription ${self.input.subscription_id} - skipping"
    )
  }
}

resource "azurerm_lighthouse_definition" "this" {
  name               = "${var.offer_name} - ${var.accuknox_verification_token}"
  description        = var.offer_description
  managing_tenant_id = var.managing_tenant_id
  scope              = "/subscriptions/${local.context_subscription_id}"

  dynamic "authorization" {
    for_each = var.authorizations
    content {
      principal_id                  = authorization.value.principal_id
      principal_display_name        = authorization.value.principal_display_name
      role_definition_id            = authorization.value.role_definition_id
      delegated_role_definition_ids = authorization.value.delegated_role_definition_ids
    }
  }

  depends_on = [terraform_data.resource_provider_registration]
}

resource "azurerm_lighthouse_assignment" "this" {
  for_each = local.target_subscription_ids

  scope                    = "/subscriptions/${each.value}"
  lighthouse_definition_id = azurerm_lighthouse_definition.this.id

  depends_on = [terraform_data.resource_provider_registration]
}

data "azuread_service_principal" "accuknox" {
  count     = var.enable_auto_policy ? 1 : 0
  client_id = trimspace(var.accuknox_app_client_id)
}

resource "azurerm_role_assignment" "accuknox_resource_policy_contributor" {
  count = var.enable_auto_policy ? 1 : 0

  scope                = "/providers/Microsoft.Management/managementGroups/${local.root_management_group_id}"
  role_definition_name = "Resource Policy Contributor"
  principal_id         = data.azuread_service_principal.accuknox[0].object_id
  principal_type       = "ServicePrincipal"
  description          = "AccuKnox tenant-wide policy support service principal"
}

resource "azurerm_policy_definition" "auto_onboard" {
  for_each = local.policy_scope_management_group_ids

  name                = var.policy_definition_name
  display_name        = "Auto-assign AccuKnox Lighthouse to new subscriptions"
  description         = "Creates a Lighthouse assignment for the shared AccuKnox registration definition in every subscription that does not have one."
  policy_type         = "Custom"
  mode                = "All"
  management_group_id = "/providers/Microsoft.Management/managementGroups/${each.value}"

  metadata = jsonencode({
    category = "Lighthouse"
    version  = "2.0.0"
  })

  parameters = jsonencode({
    lighthouseDefinitionId = {
      type = "String"
      metadata = {
        displayName = "Lighthouse registration definition ID"
        description = "Resource ID of the shared AccuKnox Lighthouse registration definition."
      }
    }
  })

  policy_rule = jsonencode({
    if = {
      field  = "type"
      equals = "Microsoft.Resources/subscriptions"
    }
    then = {
      effect = "deployIfNotExists"
      details = {
        type              = "Microsoft.ManagedServices/registrationAssignments"
        deploymentScope   = "Subscription"
        existenceScope    = "Subscription"
        evaluationDelay   = "AfterProvisioning"
        roleDefinitionIds = [local.owner_role_definition_id]
        existenceCondition = {
          allOf = [
            {
              field  = "type"
              equals = "Microsoft.ManagedServices/registrationAssignments"
            },
            {
              field  = "Microsoft.ManagedServices/registrationAssignments/registrationDefinitionId"
              equals = "[parameters('lighthouseDefinitionId')]"
            }
          ]
        }
        deployment = {
          location = var.deployment_location
          properties = {
            mode = "incremental"
            parameters = {
              lighthouseDefinitionId = {
                value = "[parameters('lighthouseDefinitionId')]"
              }
            }
            template = {
              "$schema"      = "https://schema.management.azure.com/schemas/2018-05-01/subscriptionDeploymentTemplate.json#"
              contentVersion = "1.0.0.0"
              parameters = {
                lighthouseDefinitionId = { type = "string" }
              }
              variables = {
                assignmentName = "[guid(parameters('lighthouseDefinitionId'), subscription().subscriptionId)]"
              }
              resources = [
                {
                  type       = "Microsoft.ManagedServices/registrationAssignments"
                  apiVersion = "2020-02-01-preview"
                  name       = "[variables('assignmentName')]"
                  properties = {
                    registrationDefinitionId = "[parameters('lighthouseDefinitionId')]"
                  }
                }
              ]
            }
          }
        }
      }
    }
  })
}

resource "azurerm_management_group_policy_assignment" "auto_onboard" {
  for_each = local.policy_scope_management_group_ids

  name                 = var.policy_assignment_name
  display_name         = "AccuKnox Lighthouse auto-onboarding (${each.value})"
  description          = "Delegates every subscription under this management group to AccuKnox via Azure Lighthouse. Excluded scopes are never delegated."
  management_group_id  = "/providers/Microsoft.Management/managementGroups/${each.value}"
  policy_definition_id = azurerm_policy_definition.auto_onboard[each.key].id
  location             = var.policy_assignment_location
  enforce              = true
  not_scopes           = local.policy_not_scopes

  identity {
    type = "SystemAssigned"
  }

  parameters = jsonencode({
    lighthouseDefinitionId = { value = azurerm_lighthouse_definition.this.id }
  })
}

resource "azurerm_role_assignment" "auto_onboard_owner" {
  for_each = local.policy_scope_management_group_ids

  scope              = "/providers/Microsoft.Management/managementGroups/${each.value}"
  role_definition_id = local.owner_role_definition_id
  principal_id       = azurerm_management_group_policy_assignment.auto_onboard[each.key].identity[0].principal_id
  principal_type     = "ServicePrincipal"
  description        = "AccuKnox Lighthouse auto-onboarding policy identity"
}

resource "terraform_data" "auto_onboard_remediation" {
  for_each = local.policy_scope_management_group_ids

  triggers_replace = [azurerm_management_group_policy_assignment.auto_onboard[each.key].id]

  provisioner "local-exec" {
    command = "az policy remediation create --name \"accuknox-lighthouse-${formatdate("YYYYMMDD-hhmmss", timestamp())}\" --policy-assignment \"${azurerm_management_group_policy_assignment.auto_onboard[each.key].id}\" --management-group \"${each.value}\" --resource-discovery-mode ExistingNonCompliant"
  }

  depends_on = [
    azurerm_role_assignment.auto_onboard_owner,
    azurerm_lighthouse_assignment.this,
  ]
}

output "mode" {
  description = "Subscription selection mode in effect."
  value       = var.mode
}

output "lighthouse_definition_id" {
  description = "Resource ID of the shared Lighthouse registration definition."
  value       = azurerm_lighthouse_definition.this.id
}

output "onboarded_subscription_ids" {
  description = "Subscriptions that receive a Lighthouse assignment from this run."
  value       = sort(tolist(local.target_subscription_ids))
}

output "skipped_inactive_subscriptions" {
  description = "Subscriptions selected by the mode rules but skipped because of their state (Disabled / Warned / Deleted)."
  value       = local.skipped_inactive_subscriptions
}

output "effective_exclusions" {
  description = "Exclusions applied to the direct assignments and to the auto-onboarding policy (not_scopes)."
  value = {
    subscription_ids     = sort(tolist(local.excluded_subscription_ids))
    management_group_ids = var.mode == "exclude" ? sort(tolist(local.excluded_management_group_ids)) : []
  }
}

output "auto_onboarding_policy_assignment_ids" {
  description = "Policy assignment IDs keyed by management group (empty when enable_auto_policy = false)."
  value       = { for mg, pa in azurerm_management_group_policy_assignment.auto_onboard : mg => pa.id }
}

output "deny_alert_infrastructure" {
  description = "Azure Policy deny alert resources (null when enable_deny_alerts is false)."
  value = var.enable_deny_alerts ? {
    resource_group_name = azurerm_resource_group.deny_alerts[0].name
    function_plan_sku   = upper(trimspace(var.deny_alert_function_plan_sku))
    event_hub_name      = azurerm_eventhub.deny_alerts[0].name
    function_app_name   = azurerm_linux_function_app.deny_alerts[0].name
    webhook_url         = local.effective_azure_alerts_webhook_url
  } : null
}
