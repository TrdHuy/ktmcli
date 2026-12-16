"""Check config paths against the pinned tree and the previous pack inputs."""

from catalogs import SOURCES
from config_paths import CATALOGS, EXTRAS, declarations, xml_path
from goods import EXTRA, files
from inputs import CLIENT, git


def check():
    assert not declarations(b'public const string Ignored = "temporary";')
    try:
        declarations(b'public const string Invalid = "Assets/Config/../invalid.xml";')
    except ValueError:
        pass
    else:
        raise AssertionError("Rejected relative paths must not escape the config folder")
    assert [xml_path(key) for key in CATALOGS] == [f"Assets/config/{name}.xml" for name in SOURCES]
    assert [xml_path(key) for key in EXTRAS] == [f"Assets/config/items/{name}.xml" for name in EXTRA]
    items = files()
    assert len(set(items)) == 33
    tree = set(git("Client", "ls-tree", "-r", "--name-only", CLIENT, "Assets/config").decode().splitlines())
    required = items + [xml_path(key) for key in (*CATALOGS, *EXTRAS, "MagicAttribLevel", "SuiteActiveProp")]
    assert all(path in tree for path in required)
    print(f"PASS {len(required)} XML references against the pinned tree")


if __name__ == "__main__":
    check()
