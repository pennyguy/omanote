#!/usr/bin/env bash
# Run offscreen with an in-memory copy of the store. No access to prompts.json.
set -euo pipefail
plugin=${1:-"$(dirname "$0")/.."}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp "$(dirname "$0")/tst_notes.qml" "$work/"
mkdir "$work/next"
cp "$plugin"/{CopyKeys.js,Format.js,NoteEditor.qml,PromptStore.qml} "$work/next/"
cd "$work"
mkdir -p qt
cp next/{CopyKeys.js,Format.js,NoteEditor.qml} qt/
python3 - <<'PY'
from pathlib import Path
s=Path("next/PromptStore.qml").read_text()
s='import QtQuick\nimport "CopyKeys.js" as CopyKeys\nQtObject {\n id: root\n readonly property int capacity: drafts.length\n readonly property QtObject preferences: QtObject {\n'+s[s.index('    property bool farsi'):s.index('  function save()')]+'  function save() {}\n}'
Path('qt/TestStore.qml').write_text(s)
PY
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input tst_notes.qml
