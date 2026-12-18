"""Prepare standalone sounds by their case-sensitive clip names."""
from layer_packs import write
from map_packs import DEST
from spells import catalog
from unit_audio import sounds


def build():
    data = catalog()
    clips = {key.removesuffix(".wav"):value for key,value in sounds(data["cast"]).items()}
    names = {row[field] for row in data["skills"].values()
             for field in ("MaleCastSound","FemaleCastSound") if row[field]}
    write(DEST/"cast-audio.json",clips)
    print("References",len(names),"available",len(names & clips.keys()),"unmatched",len(names-clips.keys()))


if __name__=="__main__":
    build()
