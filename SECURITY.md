# Security policy

## Supported versions

| Version | Supported |
| ------- | --------- |
| 0.6.x   | Yes       |
| < 0.6   | No (never published) |

Only the latest minor release receives fixes.

## Reporting a vulnerability

Please **do not** open a public issue. Report it privately through [GitHub private vulnerability reporting](https://github.com/ebronkhorst94/terraform-shared/security/advisories/new).

Include the affected module and version, the configuration needed to reproduce it, and the impact (for example: a principal outside the allow-list gains access, or data is written unencrypted).

You can expect an acknowledgement within 5 working days. Fixes are released as a patch version with a GitHub Security Advisory.

## Scope

In scope: any way a module, with its documented defaults, grants access, exposes data or weakens encryption beyond what its README and ADRs describe.

Out of scope: insecure values a consumer passes explicitly (for example, adding `*` to `allowed_principal_arns`), and findings in `examples/` that rely on placeholder values.
