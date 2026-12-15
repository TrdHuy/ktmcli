"""Compare the field, map and audio indexes against the pinned source tables."""

from xml.etree import ElementTree

from field_actors import sources
from inputs import read
from monster_catalog import Template, templates
from region_data import actor_names
from unit_audio import ACTIONS, assignments
from visuals import sounds, visuals


def check():
    tables = {
        "monster": '<List><Monster ID="01" ResName="a" Name="A"/></List>',
        "npc": '<List><NPCs><NPC ID="1" ResName="b" Name="B"/></NPCs></List>',
    }
    merged = templates(lambda _, path: tables[path.split("/")[-1].split(".")[0]])
    assert merged == {1: Template(1, "b", "B")}

    names = {}
    resources = {}
    for filename, path in (("monster", "Monster"), ("npc", "NPCs/NPC")):
        root = ElementTree.fromstring(read("Client", f"Assets/config/{filename}.xml"))
        for row in root.findall(path):
            key = int(row.attrib["ID"])
            names[key] = row.attrib["Name"]
            resources[str(key)] = row.attrib["ResName"]
    field, clips = sources()
    assert names and names == actor_names()
    assert resources == {key: value for key, value in field.items() if key != "portal"}

    actions = visuals()["monsters"]["Monsters"]
    assert actions and actions.keys() == clips.keys()
    for key, row in actions.items():
        assert key == row["ID"] and row["BundleDir"]
        assert len(clips[key]) == (8 if row["Use8Dir"] else 1)

    audio = sounds()
    bundle, voices = assignments()
    assert bundle == audio["creature"] and voices.keys() == resources.keys()
    columns = ("FightStand", "NormalStand", "Run", "Wound", "Die", "NormalAttack", "CritAttack")
    for key, resource in resources.items():
        row = audio["actors"].get(resource, {})
        assert voices[key] == {
            name: row[column] for name, column in zip(ACTIONS, columns, strict=True) if row.get(column)
        }
    print(f"PASS {len(names)} templates, {len(actions)} motion sets, {len(audio['actors'])} voice sets")


if __name__ == "__main__":
    check()
