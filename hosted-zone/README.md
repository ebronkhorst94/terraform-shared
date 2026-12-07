# hosted-zone

Public Route53 hosted zone.

## Example

```hcl
module "zone" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//hosted-zone?ref=v0.6.0"

  name = "example.com"
}
```

A runnable example lives in [examples/hosted-zone.tf](../examples/hosted-zone.tf).

## Caveats

- The zone serves nothing until the registrar's nameservers are set to `name_servers`. Anything that depends on DNS resolution (e.g. ACM DNS validation in `static-site`) blocks until delegation propagates.
- Deleting the zone breaks DNS for the domain; the module does not set `force_destroy`, so destroy fails while non-default records exist.

## Reference

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.15.5 |
| aws | >= 6.0, < 7.0 |

## Providers

| Name | Version |
| ---- | ------- |
| aws | >= 6.0, < 7.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_route53_zone.main](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_zone) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| name | Domain name of the public hosted zone, e.g. example.com | `string` | n/a | yes |
| tags | Tags applied to the hosted zone | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| name\_servers | Name servers to set at the domain registrar to delegate the zone |
| zone\_arn | ARN of the hosted zone |
| zone\_id | ID of the hosted zone |
<!-- END_TF_DOCS -->
