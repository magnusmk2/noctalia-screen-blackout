"""Explicit source allowlists shared by installation and release packaging."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PLUGIN_FILES = (
    "plugin.toml", "README.md", "LICENSE", "thumbnail.webp", "translations/en.json",
    "core.luau", "view.luau", "service.luau", "layer.luau", "widget.luau", "panel.luau",
    "tests/core_test.luau",
)
# The only binary file allowed in the publication set.
BINARY_FILES = ("screen-blackout/thumbnail.webp",)
CONTAINER_FILES = tuple(f"tests/container/{name}" for name in (
    "README.md", "Containerfile", "setup.sh", "start.sh", "u.sh", "click.sh",
    "rclick.sh", "move.sh", "focus.sh", "shot.sh", "vpointer.py",
))
ROOT_FILES = (
    ".gitignore", ".gitattributes", ".github/workflows/ci.yml",
    ".github/workflows/release.yml",
    ".github/dependabot.yml", ".github/ISSUE_TEMPLATE/bug_report.yml",
    ".github/ISSUE_TEMPLATE/feature_request.yml", ".github/ISSUE_TEMPLATE/config.yml",
    "README.md", "LICENSE", "SECURITY.md", "CONTRIBUTING.md", "CHANGELOG.md",
    "catalog.toml", "install.sh", "docs/PUBLISHING.md",
    "scripts/project_files.py", "scripts/install.py", "scripts/release.py",
    "scripts/check_project.py", "tests/test_packaging.py",
) + CONTAINER_FILES
PROJECT_FILES = tuple(sorted(ROOT_FILES + tuple(f"screen-blackout/{name}" for name in PLUGIN_FILES)))
