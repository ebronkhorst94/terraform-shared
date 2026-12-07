mock_provider "aws" {
  override_resource {
    target          = aws_route53_zone.main
    override_during = plan
    values = {
      zone_id      = "Z0123456789ABCDEFGHIJ"
      name_servers = ["ns-1.example.com", "ns-2.example.net"]
    }
  }
}

variables {
  name = "example.com"
  tags = { Environment = "test" }
}

run "public_zone" {
  command = plan

  assert {
    condition     = aws_route53_zone.main.name == "example.com"
    error_message = "Zone must be created with the given name."
  }

  assert {
    condition     = length(aws_route53_zone.main.vpc) == 0
    error_message = "Zone must be public (no VPC association)."
  }

  assert {
    condition     = aws_route53_zone.main.tags["Environment"] == "test"
    error_message = "Zone must carry the given tags."
  }

  assert {
    condition     = tolist(output.name_servers) == tolist(["ns-1.example.com", "ns-2.example.net"])
    error_message = "Module must output the zone name servers."
  }

  assert {
    condition     = output.zone_id == "Z0123456789ABCDEFGHIJ"
    error_message = "Module must output the zone ID."
  }
}

run "trailing_dot_accepted" {
  command = plan

  variables {
    name = "sub.example.com."
  }

  assert {
    condition     = aws_route53_zone.main.name == "sub.example.com."
    error_message = "Fully qualified name with trailing dot must be accepted."
  }
}

run "invalid_name" {
  command = plan

  variables {
    name = "not a domain"
  }

  expect_failures = [var.name]
}
