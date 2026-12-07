output "zone_id" {
  description = "ID of the hosted zone"
  value       = aws_route53_zone.main.zone_id
}

output "zone_arn" {
  description = "ARN of the hosted zone"
  value       = aws_route53_zone.main.arn
}

output "name_servers" {
  description = "Name servers to set at the domain registrar to delegate the zone"
  value       = aws_route53_zone.main.name_servers
}
