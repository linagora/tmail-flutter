## Configuration JMAP updated properties

### Context
- On a folder refresh, Twake Mail reads the folders listed by `Mailbox/changes`.
  It asks only for the properties the server says it changed (`updatedProperties`),
  often just the counters, and merges them into the cached folders.
- When the server does not tell which properties changed, the specification
  expects all of them. Stalwart answers only the folder ids instead: Twake Mail
  then sends a second request, for all the properties.

### How to config
In [env.file]:
- To ask only for the updated properties (default):
```JMAP_UPDATED_PROPERTIES_ENABLED=true```
    or leave it empty, or remove the key.
- To always ask for all the properties, which saves the second request on Stalwart:
```JMAP_UPDATED_PROPERTIES_ENABLED=false```
