# Data disks are keyed by name with an explicit slot

Data disks are a map from name to settings, and each one declares its own SCSI slot. The name becomes the disk serial, so the guest finds it under `/dev/disk/by-id`.

## Considered Options

- **Ordered list, slot derived from position**: shorter to write, but removing or reordering an entry shifts every later disk to another slot, so serials stop matching the data they describe.
- **Map with slots derived from sorted names**: has the same flaw, because adding a name shifts the ones after it.
