terraform {
  required_providers {
    routeros = {
      source = "terraform-routeros/routeros"
    }
    radarr = {
      source  = "devopsarr/radarr"
      version = "2.6.0"
    }
  }
}

variable "ipv6_bridge_ip" {
  type        = string
  description = "IPv6 address for the bridge interface"
}

variable "ipv6_prefix" {
  type        = string
  description = "Prefix length for the IPv6 address"
}

variable "snmp_authentication_password" {
  description = "SNMP authentication password"
  type        = string
  sensitive   = true
}
variable "snmp_encryption_password" {
  description = "SNMP encryption password"
  type        = string
  sensitive   = true
}

module "mikrotik" {
  source                       = "./modules/mikrotik"
  ipv6_bridge_ip               = var.ipv6_bridge_ip
  ipv6_prefix                  = var.ipv6_prefix
  snmp_authentication_password = var.snmp_authentication_password
  snmp_encryption_password     = var.snmp_encryption_password
}

module "grafana" {
  source = "./modules/grafana"
}

moved {
  from = module.graphana
  to   = module.grafana
}

module "wud" {
  source = "./modules/wud"
}

variable "tfuserpass" {
  type        = string
  description = "Password for the device"
  sensitive   = true
}

variable "radarr_api_key" {
  type        = string
  description = "API key for Radarr"
  sensitive   = true
}

variable "radarr_auth_password" {
  type        = string
  description = "Password for Radarr's Forms login"
  sensitive   = true
}

provider "radarr" {
  url     = "http://localhost:7878"
  api_key = var.radarr_api_key
}

provider "routeros" {
  hosturl  = "https://nev-core-01.local" # env ROS_HOSTURL or MIKROTIK_HOusername    
  username = "tfuser"                    # env ROS_USERNAME or MIKROTIK_USER
  password = var.tfuserpass              # env ROS_PASSWORD or MIKROTIK_PASSWORD
  insecure = true                        # env ROS_INSECURE or MIKROTIK_INSECURE
}

module "arr" {
  source               = "./modules/arr"
  radarr_api_key       = var.radarr_api_key
  radarr_auth_password = var.radarr_auth_password
  providers = {
    radarr = radarr
  }
}

import {
  to = module.arr.radarr_media_management.settings
  id = ""
}

import {
  to = module.arr.radarr_quality_profile.ultra_hd
  id = module.arr.ultra_hd_profile_id
}

