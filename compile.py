from pathlib import Path

with Path("plugin.lua").open("w") as plugin:
    for d in Path("modules").iterdir():
        if d.name.startswith("_"):
            continue

        plugin.write(d.read_text())
        plugin.write("\n")
    plugin.write(Path("main.lua").read_text())
