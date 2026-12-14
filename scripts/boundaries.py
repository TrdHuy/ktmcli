"""Conservative checks for explicit module edges. Dynamic access still needs review."""
import re
import sys
from pathlib import Path

root = Path(sys.argv[1] if len(sys.argv)>1 else 'client')
categories = {'app','ui','infra','game','tests'}
assert {p.name for p in root.iterdir() if p.is_dir() and not p.name.startswith('.')}==categories
assert '[autoload]' not in (root/'project.godot').read_text().lower()
assert (root/'export_presets.cfg').read_text().count('check.gd,tests/*')==2
blocked = re.compile(r'\b(get_parent|get_owner|find_parent|find_child|get_node|get_node_or_null|Callable|call_deferred|emit_signal|class_name)\b|/root/|\$"?(?:\.\.|/)|get_tree\(\)\.(root|current_scene|call_group)')
edges = 0
for file in sorted(root.rglob('*.gd')):
    path = file.relative_to(root)
    text = file.read_text()
    if path.name!='check.gd':
        assert not blocked.search(text),path
    if path.parts[0] in {'game','ui','app'}:
        assert not re.search(r'HTTPRequest|FileAccess|user://|StreamPeer',text),path
    if path.parts[0] in {'ui','game'}:
        assert 'http://' not in text and 'https://' not in text,path
    for ref in re.findall(r'res://([\w./-]+\.gd)\b',text):
        target = Path(ref)
        assert '..' not in target.parts and target.is_relative_to(path.parent), (path,ref)
        assert target.parts[0]!='tests' or path==Path('check.gd'),(path,ref)
        assert target.name not in {'main.gd','check.gd'} or path==Path('check.gd'),(path,ref)
        print('EDGE',path,'->',ref)
        edges += 1
    for line in text.splitlines():
        if '.connect(' in line or '.emit(' in line:
            print('REVIEW EVENT',path,line.strip())
print('PASS category roots, static edges, parent lookups, exports',edges)
