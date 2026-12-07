resource "aws_security_group" "main" {
  name        = local.service_name
  description = "Service-specific paths for ${local.service_name}"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, { Name = local.service_name })
}

resource "aws_vpc_security_group_egress_rule" "connections" {
  for_each = var.connections

  security_group_id            = aws_security_group.main.id
  referenced_security_group_id = each.value.security_group_id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
  description                  = "${var.name} to ${each.key}"
}

resource "aws_vpc_security_group_ingress_rule" "connections" {
  for_each = var.connections

  security_group_id            = each.value.security_group_id
  referenced_security_group_id = aws_security_group.main.id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
  description                  = "${var.name} to ${each.key}"
}

resource "aws_vpc_security_group_ingress_rule" "load_balancer" {
  for_each = var.load_balancer != null ? { main = var.load_balancer } : {}

  security_group_id            = aws_security_group.main.id
  referenced_security_group_id = each.value.security_group_id
  ip_protocol                  = "tcp"
  from_port                    = var.container_port
  to_port                      = var.container_port
  description                  = "Load balancer to ${var.name}"
}

resource "aws_vpc_security_group_egress_rule" "load_balancer" {
  for_each = var.load_balancer != null ? { main = var.load_balancer } : {}

  security_group_id            = each.value.security_group_id
  referenced_security_group_id = aws_security_group.main.id
  ip_protocol                  = "tcp"
  from_port                    = var.container_port
  to_port                      = var.container_port
  description                  = "Load balancer to ${var.name}"
}
