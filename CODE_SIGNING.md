# Code signing policy

Free code signing provided by [SignPath.io](https://about.signpath.io), certificate by [SignPath Foundation](https://signpath.org).

Streamline's Windows program and installer are built from this public repository by GitHub Actions
(`.github/workflows/windows.yml`), on GitHub-hosted runners only, and signed through SignPath. Builds of pull requests
are never signed. Until the project is approved by SignPath Foundation, Windows builds are unsigned.

## Team roles

| Role | Members | Responsibility |
| --- | --- | --- |
| Authors (committers) | [@whozdgt](https://github.com/whozdgt) | Write and merge changes to this repository |
| Reviewers | [@whozdgt](https://github.com/whozdgt) | Review every change from anyone who isn't a committer before it's merged |
| Approvers | [@whozdgt](https://github.com/whozdgt) | Approve each signing request, one per release |

Every member uses multi-factor authentication for GitHub and for SignPath.

## What gets signed

- `musicplayer.exe`, the Streamline program, built from this repository's source.
- `Streamline-Setup.exe`, the installer, built with Inno Setup from `packaging/windows/streamline.iss`.

Both carry the product name "Streamline" and the release's version. Libraries from other open-source projects that
Streamline ships with (Qt, mpv, FFmpeg, TagLib and their dependencies, listed in `THIRD-PARTY.txt` in every download)
are included as their projects build them and are not signed by this project. The installer comes with an uninstaller
(Settings › Apps › Streamline › Uninstall).

## Privacy

Streamline only connects to other systems when you use a feature that needs them: the music servers you add, the
optional Streamline account (sign-in, friends, saved points, pets and notes), lyrics and artist pictures, and checking
for updates. The [privacy policy](https://whozdgt.github.io/streamline/privacy.html) describes each of these: what is sent, where to, and the setting that switches it off.
