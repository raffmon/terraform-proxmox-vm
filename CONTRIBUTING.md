# Contributing

This project follows a [code of conduct](CODE_OF_CONDUCT.md).

Report security problems as described in the [security policy](SECURITY.md), not in an issue.

## Development

```sh
tofu init && tofu test   # or: terraform init && terraform test
tofu fmt -recursive
tflint --recursive
terraform-docs .         # updates the reference in the README
```

Tests use a mocked provider, so they need no Proxmox VE server. A change in behavior needs a test that fails without it.

## Pull requests

- `main` only accepts pull requests, and every check must pass.
- [Sign your commits](https://docs.github.com/authentication/managing-commit-signature-verification).
- Pull requests are squashed, and the title becomes the commit. It follows [Conventional Commits](https://www.conventionalcommits.org) with a scope, in lowercase: `fix(disks): keep serial on resize`.
- The title also decides the release: `fix` publishes a patch and `feat` a minor version. Other types publish nothing. `!`, as in `feat(disks)!: ...`, marks a breaking change.
