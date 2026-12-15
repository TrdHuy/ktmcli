"""Read offline activity configs into the numbered fields used by the client.

XML names, including spelling, belong to the existing resource format. The
online client receives these models via protobuf and never reads a local
config as proof of eligibility for a reward.
"""
import re
from xml.etree import ElementTree


def number(value):
    if value is None:
        return 0
    value = value.strip()
    if not re.fullmatch(r"[+-]?[0-9]+", value):
        raise ValueError(value)
    result = int(value)
    if not -(2**31) <= result < 2**31:
        raise ValueError(value)
    return result


def boolean(value):
    return {None: False, "true": True, "false": False, "1": True, "0": False}[value.strip() if value else value]


def text(node, key):
    return node.findtext(key)


def item(node):
    return [number(node.get("ItemID")), number(node.get("Number"))]


def roll(node):
    return [item(child) + [number(child.get("Rate"))] for child in node.findall("RollAwardItem")]


def read_node(node, kind):
    if kind == "BonusDownload":
        return [boolean(node.get("CanRevice")), list(map(item, node.findall("BonusItems")))]
    if kind == "RechageAcitivty":
        return [read_node(child, name) if (child := node.find("_" + name)) is not None else None
                for name in ("TotalConsume", "TotalRechage", "FistRechage", "DayRechage")]
    if kind == "FistRechage":
        return [list(map(item, node.findall("TotalItem"))), node.get("Title"), number(node.get("AtivityID")), None]
    if kind in ("DayRechage", "TotalRechage", "TotalConsume"):
        tag = "ConsumeAward" if kind == "TotalConsume" else kind + "Award"
        return [[[number(c.get("ID")), number(c.get("MinYuanBao")), c.get("GoodsIDs")]
                 for c in node.findall(tag)], None]
    if kind == "EveryDayOnLineEvent":
        rows = [[number(c.get("StepID")), number(c.get("TimeSecs")), roll(c)] for c in node.findall("Item")]
        return [node.get("Name"), boolean(node.get("IsOpen")), rows, 0, 0, None]
    if kind == "SevenDaysLogin":
        rows = [[roll(c), number(c.get("ID")), number(c.get("Days"))] for c in node.findall("Item")]
        return [rows, node.get("Name"), boolean(node.get("IsOpen")), number(text(node, "SeriesLoginNum")),
                number(text(node, "SeriesLoginGetAwardStep")), text(node, "SeriesLoginAwardGoodsID")]
    if kind == "TotalDayLoginSeries":
        rows = [[number(c.get("ID")), number(c.get("TimeOl")), c.get("GoodsID")] for c in node.findall("Gift")]
        return [rows, node.get("Name"), boolean(node.get("IsOpen")), number(text(node, "LoginNum")), number(text(node, "Flag"))]
    if kind == "LevelUpGiftConfig":
        rows = [[number(c.get("ID")), number(c.get("ToLevel")), c.get("LevelUpGift")] for c in node.findall("LevelUpItem")]
        return [rows, [number(c.text) for c in node.findall("BitFlags/int")]]
    if kind == "ConfigCard":
        return [[[number(c.get("Day")), c.get("ItemCard")] for c in node.findall("Card")]]
    if kind == "YueKaData":
        config = node.find("Config")
        return [boolean(text(node, "HasYueKa")), number(text(node, "CurrDay")), text(node, "AwardInfo"),
                number(text(node, "RemainDay")), read_node(config, "ConfigCard") if config is not None else None,
                number(text(node, "BoundToken")), text(node, "Slogan")]
    raise ValueError(kind)


def decode(xml):
    root = ElementTree.fromstring(xml)
    def fields(value):
        if not isinstance(value, list):
            return value
        return {index: [fields(row) for row in v] if isinstance(v, list) else v
                for index, v in enumerate(value, 1)}
    result = read_node(root, root.tag)
    if root.tag == "RechageAcitivty":
        return {i: fields(page) for i, page in enumerate(result, 1)}
    if root.tag == "YueKaData":
        result[4] = fields(result[4])
    return fields(result)
