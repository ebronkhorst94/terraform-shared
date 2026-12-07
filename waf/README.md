# waf

Regional WAFv2 web ACL for Application Load Balancers. Rate limits by source IP, optionally
requires a header to be present, and delivers request logs to a dedicated CloudWatch group.

The default action is **allow**. Blocks are explicit, because the ALB listener is expected to
already reject unrouted paths and a default-block ACL adds a way to lock a service out of
itself during a rule change.

## Caveats

WAF inspects the HTTP upgrade request of a websocket connection and nothing after it. The
rate limit therefore counts connection attempts, not frames.

`required_header` checks presence only. It cannot verify a signature or any other value, so
it sheds unauthenticated scanner traffic but is not an authentication control.

`enable_common_rule_set` defaults to false. `AWSManagedRulesCommonRuleSet` body and size
rules reject large form posts and websocket upgrades; enable it with measured exclusions.

Authorization and cookie headers are always redacted from WAF logs. `redacted_headers` adds to that baseline rather than replacing it.

`rate_limit` defaults to 1000 requests per five-minute window, counted per source IP and scoped only to `protected_path_prefix`. Requests outside the prefix are not counted and not blocked. Since `protected_path_prefix` defaults to `/`, the limit applies site-wide by default.

## Usage

```hcl
module "waf" {
  source = "git::https://github.com/ebronkhorst94/terraform-shared.git//waf?ref=v0.6.0"

  name        = "example"
  environment = "staging"

  resource_arns = { alb = module.alb.arn }

  protected_path_prefix = "/v1/"
  required_header       = "X-Example-Signature"
  redacted_headers      = ["X-Example-Signature"]
}
```
