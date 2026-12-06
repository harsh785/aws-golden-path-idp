variable "name" {
  description = "Name prefix for the VPC and its resources."
  type        = string
  nullable    = false

  validation {
    condition     = length(trimspace(var.name)) > 0
    error_message = "name must contain a non-whitespace character."
  }
}

variable "vpc_cidr" {
  description = "Canonical IPv4 VPC CIDR with a prefix length between /16 and /22."
  type        = string
  nullable    = false

  validation {
    condition = (
      can(regex("^[0-9.]+/(1[6-9]|2[0-2])$", var.vpc_cidr)) &&
      try(cidrsubnet(var.vpc_cidr, 0, 0) == var.vpc_cidr, false)
    )
    error_message = "vpc_cidr must be a canonical IPv4 network in the /16 to /22 range."
  }
}

variable "az_slots" {
  description = "Map of Availability Zone names to distinct subnet slots from 0 to 7. Keep assigned slots stable."
  type        = map(number)
  nullable    = false

  validation {
    condition = (
      length(var.az_slots) >= 2 &&
      length(distinct(values(var.az_slots))) == length(var.az_slots) &&
      alltrue([
        for slot in values(var.az_slots) :
        try(slot >= 0 && slot <= 7 && slot == floor(slot), false)
      ])
    )
    error_message = "az_slots must specify at least two Availability Zones with distinct integer slots from 0 to 7."
  }
}

variable "nat_mode" {
  description = "Private IPv4 egress mode: none, single, or per_az. Single uses the first AZ by name."
  type        = string
  default     = "none"
  nullable    = false

  validation {
    condition     = contains(["none", "single", "per_az"], var.nat_mode)
    error_message = "nat_mode must be none, single, or per_az."
  }
}

variable "tags" {
  description = "Common tags for module resources. The module assigns Name and reserves the EKS subnet role keys."
  type        = map(string)
  default     = {}
  nullable    = false

  validation {
    condition = alltrue([
      for key in ["kubernetes.io/role/elb", "kubernetes.io/role/internal-elb"] :
      !contains(keys(var.tags), key)
    ])
    error_message = "tags must exclude the two EKS subnet role keys, which the module assigns."
  }
}
