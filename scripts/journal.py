"""Read the quest and scheduled activity tables from the pinned client."""
import xml.etree.ElementTree as ET

from catalogs import fields
from inputs import read
from region_data import actor_names


def journal():
    tasks = {}
    schedule = {}
    for node in ET.fromstring(read("Client", "Assets/config/systemtasks.xml")).findall("Tasks/Task"):
        row = fields(node, "ID TaskClass PrevTask NextTask MinLevel MaxLevel SexCondition OccupCondition "
            "SourceNPC SourceMapCode DestMapCode DestNPC TargetType TargetNPC FallPercent TargetNum "
            "TargetMapCode BacKhoa Bac DongKhoa Experienceaward Point1 Point2 Point3 Point4 Point5 "
            "GoodsEndTime BuffID", "Title")
        for key in ("AcceptTalk DoingTalk QuestionTable CompleteTalk TargetPos PropsName Taskaward "
                    "OtherTaskaward RandomTaskaward Teleports").split():
            row[key] = node.get(key, "")
        tasks[row["ID"]] = row
    states = ("CANJOIN", "OPEN", "HASEND", "NOTOPEN")
    for node in ET.fromstring(read("Client", "Assets/config/activity/activitylist.xml")).findall("_Act"):
        row = fields(node, "ID MapCode NPCID LevelJoin", "ActivityName")
        row["MsgTips"] = node.get("MsgTips", "")
        row["State"] = states.index(node.attrib["_State"])
        row["DayOfWeek"] = list(map(int,node.attrib["DayOfWeek"].split(" ")))
        row["ItemReward"] = [int(x.text) for x in node.findall("ItemReward")]
        row["Time"] = [fields(x, "Hour=Hours Minute") for x in node.findall("Time")]
        schedule[row["ID"]] = row
    actors = actor_names()
    references = {row[key] for row in tasks.values() for key in ("TargetNPC", "DestNPC", "SourceNPC")}
    names = {key: actors[key] for key in sorted(references) if key in actors}
    return {"tasks":tasks,"schedule":schedule,"names":names}
