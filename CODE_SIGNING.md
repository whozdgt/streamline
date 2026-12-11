# Code signing policy

Streamline's Windows releases (the installer, `Streamline-Setup.exe`, and the programs and libraries inside it) are
built from this public repository by GitHub Actions (`.github/workflows/windows.yml`) on GitHub-hosted runners.

Once approved, Windows releases will be signed through the free [SignPath Foundation](https://signpath.org) programme:
free code signing provided by [SignPath.io](https://signpath.io), certificate by [SignPath Foundation](https://signpath.org).
Until then they are unsigned, and Windows may warn about them or block them.

## Team roles

| Role | Who | What they may do |
| --- | --- | --- |
| Authors | Anyone | Open a pull request |
| Reviewers and approvers | [@whozdgt](https://github.com/whozdgt) | Review and merge pull requests, and approve each signing request |

Only code merged into `main` is built for release, and only builds of `main` or of a version tag are sent for signing.
Every account with these roles uses multi-factor authentication on GitHub and on SignPath.

## What gets signed

The Windows program and installer built from this repository, and the libraries shipped with them as far as the
signing programme allows.

## Privacy

Streamline does not send anything about you anywhere unless you use a feature that needs to, such as signing in to an
account or streaming from a music server you added. See the [privacy policy](docs/privacy.html).
