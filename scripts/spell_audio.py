"""Publish the three skill sound phases using the shared PCM package format."""
from layer_packs import write
from map_packs import DEST
from unit_audio import sounds
from visuals import visuals


def build():
    source = visuals()
    clips = {key.removesuffix(".wav"):value for key,value in sounds(source["actions"]["SoundBundleDir"]).items()}
    lookup = {}
    missing = set()
    for key, row in source["cues"]["effects"].items():
        phases = {}
        for phase in ("Fly","FadeOut","Explode"):
            name = row["Sound"+phase]
            if name in clips:
                phases[phase] = name
            elif name:
                missing.add(name)
        lookup[key] = phases
    write(DEST/"spell-audio.json",{"actors":lookup,"clips":clips})
    print("skills",len(lookup),"clips",len(clips),"missing",len(missing))


if __name__=="__main__":
    build()
