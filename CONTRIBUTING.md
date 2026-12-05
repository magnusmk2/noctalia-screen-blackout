# Contributing

Use a focused issue or pull request describing the user-visible problem and
reproduction steps. Please keep discussions respectful and relevant.

Check a working copy (needs `luau` and Python 3.11+):

```sh
(cd screen-blackout && luau tests/core_test.luau && luau-analyze --mode=strict core.luau)
python3 -B -m unittest discover -s tests -v
python3 -B scripts/check_project.py
python3 -B scripts/release.py
```

Some publication checks use Git's tracked-file list. Stage new intended source
files before running them; do not stage private files.
Put rules in `core.luau` and cover them in `tests/core_test.luau`. Click through
UI and input changes in the disposable desktop in `tests/container/` rather than
your own session, and check the effect (focus, pixels, log), not only screenshots.
Keep a Restore all binding available when testing on a real desktop.

Keep the manifest and catalog versions and metadata aligned. Use an API member
only if it is available at the declared `plugin_api`; the official validator
(`noctalia-dev/official-plugins`, community profile) reports the level each needs. Do not
introduce hard-coded monitor names, personal paths, or a mandatory network
service. State which display behavior was actually observed during testing.

Contributors must have permission to submit their changes. Contributions to original project files use this
project's MIT licence. AI-assisted contributions are welcome when the
contributor understands, reviews, tests, and can account for the submitted code.
Report vulnerabilities according to SECURITY.md.
