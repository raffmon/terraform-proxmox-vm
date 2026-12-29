# The template applies only at creation

The provider replaces a VM, including its data disks, when any `clone` argument changes, so bumping a template ID or changing the main storage would destroy data. The module ignores changes to `clone` after creation: a new template only affects new VMs, and a storage change moves the disks instead.

## Consequences

Changing `template_id` on an existing VM shows no diff. Rebuilding from a new template is a deliberate act, through `-replace`.
