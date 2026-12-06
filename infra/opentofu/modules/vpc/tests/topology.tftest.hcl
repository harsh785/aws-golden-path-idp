mock_provider "aws" {}

variables {
  name     = "portfolio-test"
  vpc_cidr = "10.42.0.0/16"
  az_slots = {
    us-east-1a = 0
    us-east-1b = 2
  }
}

run "isolated_private_subnets" {
  command = plan

  assert {
    condition     = aws_vpc.this.enable_dns_support && aws_vpc.this.enable_dns_hostnames
    error_message = "The VPC must enable DNS support and hostnames."
  }

  assert {
    condition = (
      aws_subnet.public["us-east-1a"].cidr_block == "10.42.0.0/20" &&
      aws_subnet.public["us-east-1b"].cidr_block == "10.42.32.0/20" &&
      aws_subnet.private["us-east-1a"].cidr_block == "10.42.128.0/20" &&
      aws_subnet.private["us-east-1b"].cidr_block == "10.42.160.0/20"
    )
    error_message = "Public and private CIDRs must use their assigned slots."
  }

  assert {
    condition = alltrue([
      for az in keys(var.az_slots) :
      aws_subnet.public[az].tags["kubernetes.io/role/elb"] == "1" &&
      aws_subnet.private[az].tags["kubernetes.io/role/internal-elb"] == "1" &&
      !aws_subnet.public[az].map_public_ip_on_launch &&
      !aws_subnet.private[az].map_public_ip_on_launch
    ])
    error_message = "Both subnet tiers must expose the correct EKS role tag and disable automatic public IPs."
  }

  assert {
    condition = (
      aws_route.public_default.destination_cidr_block == "0.0.0.0/0" &&
      length(aws_route_table_association.public) == 2 &&
      length(aws_route_table_association.private) == 2 &&
      length(aws_eip.nat) == 0 &&
      length(aws_nat_gateway.this) == 0 &&
      length(aws_route.private_default) == 0
    )
    error_message = "The default topology must associate both subnet tiers and omit NAT and private default routes."
  }
}

run "shared_nat_gateway" {
  command = plan

  variables {
    nat_mode = "single"
  }

  override_resource {
    target = aws_nat_gateway.this["us-east-1a"]
    values = { id = "nat-00000000000000001" }
  }

  assert {
    condition = (
      length(aws_nat_gateway.this) == 1 &&
      length(aws_eip.nat) == 1 &&
      length(aws_route.private_default) == 2 &&
      alltrue([
        for route in values(aws_route.private_default) :
        route.destination_cidr_block == "0.0.0.0/0" &&
        route.nat_gateway_id == "nat-00000000000000001"
      ])
    )
    error_message = "Each private default route must use the single NAT gateway in the first AZ."
  }
}

run "same_az_nat_gateways" {
  command = plan

  variables {
    nat_mode = "per_az"
  }

  override_resource {
    target = aws_nat_gateway.this["us-east-1a"]
    values = { id = "nat-00000000000000001" }
  }

  override_resource {
    target = aws_nat_gateway.this["us-east-1b"]
    values = { id = "nat-00000000000000002" }
  }

  assert {
    condition = (
      length(aws_nat_gateway.this) == 2 &&
      length(aws_eip.nat) == 2 &&
      aws_route.private_default["us-east-1a"].nat_gateway_id == "nat-00000000000000001" &&
      aws_route.private_default["us-east-1b"].nat_gateway_id == "nat-00000000000000002"
    )
    error_message = "Each private subnet must route through its own AZ's NAT gateway."
  }
}

run "reject_duplicate_slots" {
  command = plan

  variables {
    az_slots = {
      us-east-1a = 1
      us-east-1b = 1
    }
  }

  expect_failures = [var.az_slots]
}
