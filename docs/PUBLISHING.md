# Public repository readiness

Reviewed on **2026-10-26** for the intended use: a user-installed desktop utility
that visually blanks selected displays in the user's own Hyprland session.

## GitHub policy assessment

The review found no conflict between that intended behavior and GitHub's
relevant hosting policies. This is a scoped review of this source package;
GitHub retains discretion over hosting and enforcement.

- **Acceptable use, authenticity and privacy:** the code is readable and the
  README describes its input interception, cursor setting, process lifecycle
  and recovery. No account impersonation, unauthorized access functionality,
  telemetry, embedded credentials, personal desktop screenshots or private
  machine configuration is included. See GitHub's
  [Acceptable Use Policies](https://docs.github.com/en/site-policy/acceptable-use-policies/github-acceptable-use-policies).
- **Malware policy:** the intended operation is explicit local-user display
  control with a recovery route. The source includes no attack infrastructure,
  covert persistence or remote command-and-control service. This review found
  none of the prohibited attack-support activity described in the
  [active malware or exploits policy](https://docs.github.com/en/site-policy/acceptable-use-policies/github-active-malware-or-exploits).
- **Rights and licensing:** all project files are original and MIT-licensed.
  Since version 2.0.0 no third-party protocol files are vendored. GitHub recommends including a licence for open-source reuse;
  it does not require every public repository to use an open-source licence.
  See [licensing a repository](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository).
- **AI tools:** this project does not generate synthetic media or promote the
  prohibited uses in GitHub's
  [synthetic media and AI tools policy](https://docs.github.com/en/site-policy/acceptable-use-policies/github-synthetic-media-and-ai-tools).
  AI-assisted development is described in the contribution guidance without
  asserting that GitHub has reviewed or endorsed the code.

## Prepared safeguards

The release and installer use explicit file allowlists. Release metadata is
normalized, with reproducible source archives and SHA-256 checksums. The
publication check validates licence presence, manifest/catalog agreement, file
sizes, unexpected binaries/symlinks (only `thumbnail.webp` is allowed), known
credential patterns and personal absolute home paths. Pattern scanning is
supplementary; contributors must still review everything they publish.

The only image, `screen-blackout/thumbnail.webp`, is a screenshot of the
disposable test desktop in `tests/container/` (a fresh test user, Noctalia's
default wallpaper and headless outputs), with no personal desktop content.
The Git repository begins with this reviewed source set, without importing
local session history, runtime state or installed build output.

GitHub Actions uses normal push/PR events, read-only repository contents,
full-commit pins for GitHub-owned actions, no persisted checkout credentials,
no repository secrets, concurrency cancellation and job time limits. The
workflow does not use privileged pull-request-target execution or interpolate
issue/PR text into shell scripts. Dependabot is configured for action updates.
These follow GitHub's [secure use guidance](https://docs.github.com/en/actions/reference/security/secure-use).

## Local checks and hosting settings

Run from the repository root:

```sh
python3 -B scripts/check_project.py
(cd screen-blackout && luau tests/core_test.luau && luau-analyze --mode=strict core.luau)
python3 -B -m unittest discover -s tests -v
python3 -B scripts/release.py
git diff --cached --check
```

The tests use temporary data directories and do not alter the working desktop
installation. Interactive checks run in the container in `tests/container/`.
The published workflow results are available in
[GitHub Actions](https://github.com/magnusmk2/noctalia-screen-blackout/actions).

## Tagged releases

Push a tag such as `v2.0.0` at a commit whose plugin manifest version matches
the tag. The release workflow calls the validation workflow, builds the
reproducible source archive and SHA-256 file, extracts that version's notes from
`CHANGELOG.md`, and publishes the release assets. Build jobs use read-only
repository access. Only the final job gets `contents: write`; it downloads
artifacts and publishes them without checking out or executing repository code.

For the 2.0.0 source set (2026-12-05): 52 Luau rule checks, strict analysis of
`core.luau`, and 10 packaging checks passed locally. Packaging checks cover
install, guarded replacement and backup, upgrade from version 1 (its helpers are
restored first), uninstall, failed-install preservation, reproducible archives
and installation from an extracted source release. ShellCheck 0.11.0 passed
(official release, checksum verified). `noctalia plugins lint` and the official
validator's community profile passed. The 43-file allowlist, credential-pattern
scan and whitespace check passed. No embedded credentials or private machine
data were found.

The public repository was published on **2026-10-27** at
[magnusmk2/noctalia-screen-blackout](https://github.com/magnusmk2/noctalia-screen-blackout).
Private vulnerability reporting, secret scanning and push protection were
confirmed enabled. Commits use GitHub's no-reply identity. Main-branch review
and required CI rules remain a maintainer choice; they have not been configured.
These settings do not imply GitHub approval of the project.

## Noctalia distribution scope

The catalog and directory layout follow Noctalia's
[source publishing guide](https://docs.noctalia.dev/noctalia/plugins/development/workflow/).
Since version 2.0.0 nothing is compiled, so the repository also works as a
remote Noctalia plugin source.

The [community store rules](https://github.com/noctalia-dev/community-plugins#what-a-plugin-is-allowed-to-be)
reject external UI helpers. Versions 1.x drew their black layer with a native
Wayland helper; version 2 uses Noctalia's own `[[layer]]` API instead, and its
only subprocesses (`sleep`, and `hyprctl` on Hyprland) are non-UI helpers, which
the rules allow when declared.
No community-store submission or GitHub publication is performed by these
preparation scripts.
