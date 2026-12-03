#!/usr/bin/env python3
"""
Synchronizes shared UI components from top-level `shared/` to each plugin's `shared/` directory.

- Detects which components from `shared/` are referenced by each plugin (including transitive dependencies).
- Copies only the needed components (plus assets if needed).
- Generates a clean, sorted `qmldir` in each plugin's `shared/` directory.
- Cleans up legacy `dms-common` directories and updates import statements.
"""

import os
import re
import shutil
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
SOURCE_SHARED = REPO_ROOT / "shared"

PRESERVE_PLUGIN_COMPONENTS = {}


def get_available_components(source_dir: Path):
    components = {}
    for f in source_dir.glob("*.qml"):
        components[f.stem] = f
    return components

def get_dependencies_in_file(filepath: Path, available_names: set):
    try:
        content = filepath.read_text(encoding="utf-8")
    except Exception:
        return set()

    deps = set()
    for name in available_names:
        # Match word boundary for component type usage: Name { or <Name> or type Name
        pattern = r'\b' + re.escape(name) + r'\b'
        if re.search(pattern, content):
            deps.add(name)
    return deps

def update_imports_in_plugin(plugin_dir: Path):
    """Replaces imports of `dms-common` with `shared` in all QML files."""
    for root, dirs, files in os.walk(plugin_dir):
        # Skip shared directory itself
        if "shared" in dirs:
            dirs.remove("shared")
        if "dms-common" in dirs:
            dirs.remove("dms-common")

        for f in files:
            if f.endswith(".qml"):
                p = Path(root) / f
                try:
                    text = p.read_text(encoding="utf-8")
                    # Replace e.g. import "./dms-common" -> import "./shared"
                    # import "../dms-common" -> import "../shared"
                    # import "../../dms-common" -> import "../../shared"
                    new_text = re.sub(r'import\s+([\'"].*?)dms-common([\'"])', r'import \1shared\2', text)
                    if new_text != text:
                        p.write_text(new_text, encoding="utf-8")
                except Exception as e:
                    print(f"Error processing {p}: {e}")

def sync_plugin(plugin_dir: Path, available_components: dict):
    available_names = set(available_components.keys())

    # 1. Update imports from dms-common -> shared
    update_imports_in_plugin(plugin_dir)

    # 2. Collect all QML files in plugin outside of shared/ and legacy dms-common/
    plugin_qml_files = []
    for root, dirs, files in os.walk(plugin_dir):
        if "shared" in dirs:
            dirs.remove("shared")
        if "dms-common" in dirs:
            dirs.remove("dms-common")
        for file in files:
            if file.endswith(".qml"):
                plugin_qml_files.append(Path(root) / file)

    target_shared = plugin_dir / "shared"
    legacy_common = plugin_dir / "dms-common"

    # Remove legacy dms-common if present
    if legacy_common.exists():
        shutil.rmtree(legacy_common)

    canonical_files = {src_file.name for src_file in available_components.values()}
    preserve_names = PRESERVE_PLUGIN_COMPONENTS.get(plugin_dir.name, set())
    preserved_entries = []
    if target_shared.exists():
        preserved_entries = [
            entry for entry in target_shared.iterdir()
            if (entry.name not in canonical_files or entry.stem in preserve_names)
            and entry.name not in {"qmldir", "assets"}
        ]

    # 3. Detect direct dependencies
    used_components = set()
    for qml_file in plugin_qml_files:
        used_components.update(get_dependencies_in_file(qml_file, available_names))
    for entry in preserved_entries:
        if entry.is_file() and entry.suffix == ".qml":
            used_components.update(get_dependencies_in_file(entry, available_names))

    # 4. Resolve transitive dependencies inside shared components
    added_new = True
    while added_new:
        added_new = False
        current_used = list(used_components)
        for comp in current_used:
            comp_file = available_components[comp]
            deps = get_dependencies_in_file(comp_file, available_names)
            for d in deps:
                if d not in used_components:
                    used_components.add(d)
                    added_new = True

    if not used_components and not preserved_entries:
        if target_shared.exists():
            shutil.rmtree(target_shared)
        return 0

    # 5. Populate plugin's shared/ directory
    staging = plugin_dir / "shared.__sync"
    if staging.exists():
        shutil.rmtree(staging)
    staging.mkdir(parents=True)

    for comp in sorted(used_components):
        if comp in preserve_names:
            continue
        src_file = available_components[comp]
        shutil.copy2(src_file, staging / src_file.name)

    plugin_assets = target_shared / "assets"
    if plugin_assets.exists():
        shutil.copytree(plugin_assets, staging / "assets", dirs_exist_ok=True)

    for entry in preserved_entries:
        destination = staging / entry.name
        if entry.is_dir():
            shutil.copytree(entry, destination, dirs_exist_ok=True)
        else:
            shutil.copy2(entry, destination)

    qmldir_lines = ["module dms.common"]
    for qml_file in sorted(staging.glob("*.qml")):
        is_singleton = bool(re.search(r"^\s*pragma\s+Singleton\b", qml_file.read_text(encoding="utf-8"), re.MULTILINE))
        prefix = "singleton " if is_singleton else ""
        qmldir_lines.append(f"{prefix}{qml_file.stem} 1.0 {qml_file.name}")

    qmldir_path = staging / "qmldir"
    qmldir_path.write_text("\n".join(qmldir_lines) + "\n", encoding="utf-8")

    if target_shared.exists():
        shutil.rmtree(target_shared)
    staging.rename(target_shared)
    return len(used_components)

def main():
    if not SOURCE_SHARED.exists():
        print(f"Error: Canonical shared directory not found at {SOURCE_SHARED}")
        sys.exit(1)

    available_components = get_available_components(SOURCE_SHARED)
    print(f"Found {len(available_components)} available components in {SOURCE_SHARED.name}/")

    plugins = [
        d for d in REPO_ROOT.iterdir()
        if d.is_dir()
        and not d.name.startswith(".")
        and d.name not in ["scripts", "shared", "node_modules"]
        and (d / "plugin.json").exists()
    ]

    plugins.sort(key=lambda p: p.name)
    print(f"Scanning {len(plugins)} plugins...")

    for plugin_dir in plugins:
        count = sync_plugin(plugin_dir, available_components)
        print(f"  [{plugin_dir.name}] -> synchronized {count} components into shared/")

    print("\nSync completed successfully.")

if __name__ == "__main__":
    main()
