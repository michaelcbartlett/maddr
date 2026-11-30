# Art sources and exports

`godot/art` contains game assets, including assets used by the illustrated
experiments. Some frame paths are assembled from JSON manifests at runtime;
a missing literal filename reference does not establish that an image is unused.

This folder keeps editable PixelStudio projects, accepted source videos, workflow
definitions, references and import provenance. Those sources may be needed to
rebuild an atlas or its matching normal maps. They are not disposable build output.

Generated import snapshots belong under `.local/art-backups`, outside version
control. The roster importers use that location. Legacy `before-*`, `previous-*`
and timestamped snapshot names are also ignored so other tools cannot add them
back accidentally. Python bytecode, Godot caches, builds and test results are
ignored separately.

The 29 November 2026 cleanup removed superseded PixelStudio snapshots after
checking that their tracked contents were unchanged. They remain recoverable
from commit `3a788734`, under `export/pixelstudio/before-ready-roster-*`,
`before-full-review-det-ash`, `previous-cop`, `previous-det` and the two
`cop-*-improved.before-20261122-*` folders. The duplicate dog-hole backup and
detective `_before-v2` reference matched the live paths in that same commit.

Keep source art, deliberate animation libraries and prototype assets until their
consumers are removed or migrated. Git history preserves the deleted tracked
snapshots; this cleanup does not rewrite history or shrink existing Git packs.
