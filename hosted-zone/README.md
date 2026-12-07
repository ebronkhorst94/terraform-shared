# hosted-zone

Public Route53 hosted zone.

## Caveats

- The zone serves nothing until the registrar's nameservers are set to `name_servers`. Anything that depends on DNS resolution (e.g. ACM DNS validation in `static-site`) blocks until delegation propagates.
- Deleting the zone breaks DNS for the domain; the module does not set `force_destroy`, so destroy fails while non-default records exist.
