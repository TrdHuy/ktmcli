"""Compile unmodified upstream models outside the repository and compare results."""

import os
import shutil
import subprocess
import tempfile
import zipfile
from pathlib import Path

from inputs import CLIENT, SCENE, STICK_SOURCES, read
from catalogs import SOURCES
from reference_scene import scene_helpers, item_keys, enum_types
from visuals import FILES


VISIT_SOURCES = [
    "FSPlay/KiemVu/PlatformUserLogin.cs", "Server/Data/ServerListDataEx.cs",
    "FSPlay/GameFramework/Logic/Classes.cs",
]
ROUTE_SOURCES = [
    "FSPlay/KiemVu/Logic/Services/KuaFuLoginManager.cs",
    "Server/Data/WebLoginToken.cs", "Server/Data/KuaFuServerLoginData.cs",
]
NUMBER_SOURCES = [
    "FSPlay/GameFramework/Logic/StdErrorCode.cs",
    "FSPlay/Drawing/Point.cs", "FSPlay/Drawing/PointF.cs", "FSPlay/GameEngine/Common/ConvertExt.cs",
    "FSPlay/GameEngine/Logic/Enumeration.cs", "FSPlay/KiemVu/Entities/Enumerations.cs",
    "FSPlay/GameEngine/Network/Protocol/TCPConsts.cs",
]


def compare(kind, label, total, sources, libraries=()):
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        if kind == "validation":
            util = read("Client", "Assets/Scripts/FSPlay/KiemVu/Utils.cs").decode("utf-8-sig")
            start = util.index("public static string BasicNormalizeString(")
            stop = util.index("public static uint ParseNumber(", start)
            (folder / "Utils.cs").write_text(
                "using System; using System.Text.RegularExpressions; public static class Utils {\n"
                + util[start:stop] + "\n#endregion\n}\n"
            )
        if kind == "tiles":
            from reference_tiles import stage_tiles
            stage_tiles(folder)
        if kind == "archive":
            from inputs import git
            entries = git("Client", "ls-tree","-r","--name-only",CLIENT,"Assets/Plugins/SharpZLib").decode().splitlines()
            for key in entries:
                if key.endswith(".cs"):
                    source = folder / key
                    source.parent.mkdir(exist_ok=True,parents=True)
                    source.write_bytes(read("Client",key))
        if kind == "conversions":
            enum_types(folder, ("MoneyType","GuildRank","FamilyRank","Sex","Direction","Direction16"))
        if kind == "conditions":
            enum_types(folder, ("KE_STATE", "KE_NPC_DOING"))
            source = read("Client", "Assets/Scripts/FSPlay/GameEngine/Sprite/GSprite.cs").decode("utf-8-sig")
            lifetime = source.index("public class SpriteSeriesState")
            end = source.index("\n    }", lifetime) + 6
            states = source.index("private Dictionary<KE_STATE, SpriteSeriesState>")
            stop = source.index("#endregion", states)
            (folder / "ConditionsProbe.cs").write_text(
                "using System.Collections.Generic; using static FSPlay.KiemVu.Entities.Enum;\n"
                + source[lifetime:end] + "\npartial class Probe {\n"
                + source[states:stop] + "\n}\n")
        if kind == "formatting":
            enum_types(folder, ("MoneyType","GuildRank","FamilyRank","Sex"))
            (folder / "PlayConstants.cs").write_bytes(read("Client",
                "Assets/Scripts/FSPlay/KiemVu/Logic/Global/KTGlobal_Config.cs"))
            source = read("Client","Assets/Scripts/FSPlay/KiemVu/Logic/Global/KTGlobal_Conversion.cs").decode("utf-8-sig")
            start = source.index("private const string MoneyIconBundleDir")
            members = [source[start:source.index("public static void GetMoneyDisplayImage(",start)]]
            members.append(source[source.index("private const long OneKb"):source.index("public static string BytesToString(")])
            for name in ("string BytesToString(", "string SexToString(", "string GetMoneyName(",
                         "void GetMoneyDisplayImage(", "string GetDisplayMoney(", "string GetDisplayNumber(long?",
                         "string DisplayTime(", "string DisplayTimeHourMinuteSecondOnly(",
                         "string GetGuildRankName(", "string GetFamilyRankName("):
                first = source.index("public static " + name)
                members.append(source[first:source.index("\n        }",first)+10])
            (folder / "Labels.cs").write_text("using System; using System.Collections.Generic; "
                "using static FSPlay.KiemVu.Entities.Enum; static class KTGlobal {\n" + "\n".join(members) + "\n}")
        if kind == "windows":
            (folder / "samples.tsv").write_bytes(read("Client","tests/ClientBaseline/windows-crypto.txt"))
        if kind == "versions":
            (folder / "built-in.xml").write_bytes(read("Client","Assets/StreamingAssets/Version.xml"))
            text = read("Client","Assets/Scripts/FSPlay/KiemVu/Loader/Base/LoadVersion.cs").decode("utf-8-sig")
            (folder / "Index.cs").write_bytes(read("Client","Assets/Scripts/FSPlay/KiemVu/Loader/Base/NativeBundleInventory.cs"))
            (folder / "Log.cs").write_text("namespace UnityEngine { static class Debug { public static void LogWarning(string text) => Console.Error.WriteLine(text); } }".replace("Console.", "System.Console."))
            conversion = read("Client","Assets/Scripts/FSPlay/KiemVu/Logic/Global/KTGlobal_Conversion.cs").decode("utf-8-sig")
            start = conversion.index("private const long OneKb")
            (folder / "Units.cs").write_text(
                "using System; static class KTGlobal {\n" + conversion[start:conversion.index("#endregion",start)] + "\n}"
            )
            enum = text.index("public enum LoadVersionResult")
            method = text.index("internal static LoadVersionResult GetUpdateResult(")
            (folder / "Decision.cs").write_text(
                "using System; using FSPlay.KiemVu.Entities;\n"
                + text[enum:text.index("\n    }",enum)+6] + "\npartial class Probe {\n"
                + text[method:text.index("\n        }",method)+10] + "\n}"
            )
        if kind == "roster":
            text = read("Client", "Assets/Scripts/FSPlay/KiemVu/UI/UIRoleManager/SelectRole/UISelectRole.cs").decode("utf-8-sig")
            start = text.index("public void AddRoleList(")
            data = text[text.index("public class RoleSelectorData"):text.index("namespace FSPlay")]
            (folder / "Selector.cs").write_text(
                "using System;\n" + data + "partial class Probe {\n"
                + text[start:text.index("\n        }",start)+10] + "\n}"
            )
        if kind == "vitals":
            hud = read("Client", "Assets/Scripts/FSPlay/KiemVu/UI/Main/MainUI/RolePart/UIRolePart.cs").decode("utf-8-sig")
            play = read("Client", "Assets/Scripts/FSPlay/KiemVu/Logic/PlayZone/PlayZone_Network.cs").decode("utf-8-sig")
            methods = []
            for name in ("UpdateHP", "UpdateMP", "UpdateVitality", "UpdateExp"):
                start = hud.index("private void " + name + "(")
                methods.append(hud[start:hud.index("\n        }",start)+10])
            start = play.index("private static long GetExperienceAward(")
            methods.append(play[start:play.index("\n    }",start)+6])
            (folder / "Display.cs").write_text(
                "using System; partial class Probe {\n" + "\n".join(methods) + "\n}"
            )
        if kind == "updates":
            (folder / "packets.txt").write_bytes(read("Client", "tests/ClientBaseline/windows-sortbytes.txt"))
            original = read("Client", "Assets/Scripts/FSPlay/KiemVu/Network/KT_TCPHandler_RoleAttributes.cs").decode("utf-8-sig")
            methods = []
            for name in ("ReceiveRoleAvartaChanged", "ReceiveUpdateGatherMakePoint", "ReceiveUpdateLifeSkillLevel"):
                start = original.index("public static void " + name + "(")
                end = original.index("\n        }", start) + 10
                methods.append(original[start:end])
            (folder / "Handlers.cs").write_text(
                "using System; partial class Probe {\n" + "\n".join(methods) + "\n}"
            )
        if kind == "goods":
            from goods import SOURCE, EXTRA, files
            for key in ("animatedtitle/mantletitle","repute","faction","element"):
                (folder / (Path(key).name+".xml")).write_bytes(read("Client",f"Assets/config/{key}.xml"))
            for index, name in enumerate(EXTRA):
                (folder / f"extra{index}.xml").write_bytes(read("Client",f"Assets/config/items/{name}.xml"))
            import re
            src = read("Client", SOURCE).decode("utf-8-sig")
            keys = re.findall(r"^\s*Loader.LoadItemFromPath\(bundle, Consts\.(\w+)\);",src,re.M)
            resources = dict(zip(keys,files(),strict=True))
            resources.update(MagicAttribLevel="Assets/config/items/magicattriblevel.xml",
                             SuiteActiveProp="Assets/config/items/suiteactiveprop.xml")
            fields = []
            for i, (key, filename) in enumerate(resources.items()):
                (folder / f"table{i}.xml").write_bytes(read("Client",filename))
                fields.append(f'public const string {key} = "table{i}.xml";')
            (folder / "Paths.cs").write_text("namespace FSPlay.GameEngine.Logic { static class Consts {"
                                            + "".join(fields) + "}}")
            (folder / "Loader.cs").write_text(src)
            util = read("Client","Assets/Scripts/FSPlay/KiemVu/Logic/Global/KTGlobal_Item.cs").decode("utf-8-sig")
            methods = []
            for unit,signature in [("Conversion","SexToString"),("RoleAttributes","GetElementString")]:
                src = read("Client","Assets/Scripts/FSPlay/KiemVu/Logic/Global/KTGlobal_"+unit+".cs").decode("utf-8-sig")
                start = src.index("public static string "+signature+"(")
                methods.append(src[start:src.index("\n        }",start)+10])
            skill = read("Client","Assets/Scripts/FSPlay/KiemVu/Logic/Global/KTGlobal_Skill.cs").decode("utf-8-sig")
            start = skill.index("private static string GetSeriesText(")
            methods.append(skill[start:skill.index("\n        }",start)+10])
            conversion = read("Client","Assets/Scripts/FSPlay/KiemVu/Logic/Global/KTGlobal_Conversion.cs").decode("utf-8-sig")
            start = conversion.index("public static string AttributeToString(this int")
            methods.append(conversion[start:conversion.index("\n        }",start)+10])
            ui = read("Client","Assets/Scripts/FSPlay/KiemVu/UI/Main/UISignetEnhance/UISignetEnhance.cs").decode("utf-8-sig")
            start = ui.index("private bool GetSignetInfo(")
            (folder / "SignetPanel.cs").write_text(
                "using System;using FSPlay.KiemVu.Entities.Config; namespace FSPlay.KiemVu {"
                "class SignetPanel { public class Cell { public GoodsData Data; } public Cell UI_SignetBox = new();"
                + ui[start:ui.index("\n        }",start)+10].replace("private bool", "public bool",1)+"}}")
            start = conversion.index("public static string AttributeToString(this short")
            methods.append(conversion[start:conversion.index("\n        }",start)+10])
            helpers = read("Client","Assets/Scripts/FSPlay/KiemVu/Utils.cs").decode("utf-8-sig")
            utilities = []
            for name in ("string StringReplaceFirst(","string RemoveAllHTMLTags(","float Truncate("):
                start = helpers.index("public static "+name)
                utilities.append(helpers[start:helpers.index("\n        }",start)+10])
            (folder/"Utility.cs").write_text("using System; using System.Text.RegularExpressions;"
                "namespace FSPlay.KiemVu { static class Utils {"+ "\n".join(utilities)+"}}")
            (folder/"symbols.xml").write_bytes(read("Client","Assets/config/propertydictionary.xml"))
            hidden = ("string InitBookProperty", "string InitZhenProperty", "void BuildToolTipItemInfo",
                      "string InitHorsePropertyOld",
                      "string InitActiveSuite","string GetRecommendSeriesText",
                      "string InitEquipBaseAttributes","string InitHorseProperty","string InitEquipHiddenProbs",
                      "string GetResValue","string GetAccrueByName","string InitEquipEnhance",
                      "string InitSignetProperty","string GetSeriesEnhanceByName","string GetSeriesConqueByName",
                      "string BuildEquipRequiration","bool IsItemCanBeSold", "string GetEquipTypeString", "string GetEquipPositionString",
                      "KE_EQUIP_POSITION GetEquipPositionByEquipType", "KE_ITEM_EQUIP_DETAILTYPE GetEquipType")
            for signature in (*hidden, "void ShowItemInfo", "void CloseItemInfo",
                              "string GetItemName(int itemID)","string GetItemDescInfoStringForChat",
                              "int RecaculationPercent","string GetWeaponKind", "Color GetItemColor", "bool IsCanUseEquip","Elemental GetRecommendSeries","GoodsData CreateItemPreview",
                              "int CountAllSuiteID","bool IsActive_all_ornament","int GetItemSeriesByPostion","bool GetActiveSuteIDByPos",
                              "string GetArmorResByID", "string GetWeaponResByID", "string GetHelmResByID",
                              "string GetMantleResByID", "string GetHorseResByID","int GetWeaponEnhanceType",
                              "List<ItemData> GetCrystalStonesBySplitingEquip", "List<ItemData> GetCrystalStonesBySplitingHighLevelCrystalStone", "ComposeItem GetComposeCrystalStonesProduct", "bool IsItemEquip", "GoodsData GetEquipData", "GoodsData GetWeaponData",
                              "Dictionary<KE_EQUIP_POSITION, GoodsData> GetEquips", "int GetItemCountInBag",
                              "string GetShopItemRequiration","bool IsCanBeSold","bool HaveItem",
                              "bool IsItemCanUse", "bool IsDiscountCoupon", "bool IsRefinedEquip",
                              "bool IsEquipAbleToRefineIntoFS","int CalculateTotalFSByRefiningEquip",
                              "void CalculateSignetEnhance","CalcProb GetEquipEnhanceRequirement","int CalcRefineMoney","int CalculateRefineRate",
                              "bool CanEquipEnhance","int CalculateEquipMaxEnhanceLevel","bool IsEquip","bool IsSignet",
                              "StarLevelStruct StarCalculation", "string GetItemName(GoodsData itemGD, bool includeEnhanceName = true)"):
                if signature.startswith("string GetItemName"):
                    first = util.index("public static "+signature)
                else:
                    access = "private" if signature in hidden else "public"
                    first = util.index(access+" static "+signature+"(")
                depth = 0
                for brace in re.finditer(r"[{}]",util[first:]):
                    depth += 1 if brace[0]=="{" else -1
                    if depth==0:
                        methods.append(util[first:first+brace.end()].replace("private static ", "public static ", 1))
                        break
                else:
                    raise ValueError(signature)
            from panels_reference import add_panel_sources
            add_panel_sources(folder, methods, util, conversion)
            start = util.index("private static Dictionary<int, ItemData> listHPMedicines")
            stop = util.index("\n        }", util.index("public static Dictionary<int, ItemData> ListCrystalStones",start))
            methods.append(util[start:stop+10])
            first = util.index("public static float PEEL_RESTORE_RATE_12")
            end = util.index("\n        }", util.index("private static double CalcEnhanceValue(", first))
            methods.append(util[first:end+10])
            first = util.index("private static readonly Dictionary<KE_ITEM_EQUIP_DETAILTYPE, int[]> SeriesFix")
            methods.append(util[first:util.index("\n        };",first)+11])
            first = util.index("private static bool CanEquipBeEnhance(")
            methods.append(util[first:util.index("\n        }",first)+10])
            methods.extend(re.findall(r"private const int (?:MIN|MAX)_COMMON_EQUIP = \d+;",util))
            methods.extend(re.findall(r"private const int Default(?:Male|Female)(?:Armor|Helm|Weapon) = \d+;",util))
            (folder / "parts.xml").write_bytes(read("Client","Assets/config/characteractionset.xml"))
            enum_types(folder, ("MoneyType","KE_ITEM_GENRE","KE_ITEM_EQUIP_DETAILTYPE","KE_EQUIP_POSITION","Elemental","ItemPramenter","Sex","KE_ITEM_REQUIREMENT","KE_EQUIP_WEAPON_CATEGORY"))
            (folder / "ReadItems.cs").write_text(
                "using System; using System.Linq; using System.Collections.Generic; using FSPlay.KiemVu.Entities.Config;"
                "using System.Text; using GameServer.KiemVu.Utilities; using static FSPlay.KiemVu.Entities.Config.Equip_Level;"
                "using static FSPlay.KiemVu.Entities.Enum; namespace FSPlay.KiemVu { static partial class KTGlobal {\n"
                + "\n".join(methods) + "\n}}")
        if kind == "layers":
            from inputs import SORT
            enum_types(folder, ("Sex",))
            (folder / "parts.xml").write_bytes(read("Client","Assets/config/characteractionset.xml"))
            (folder / "sort.xml").write_bytes(read("Client",SORT))
        if kind == "quests":
            source = read("Client","Assets/Scripts/FSPlay/KiemVu/Logic/Global/KTGlobal_Quest.cs").decode("utf-8-sig")
            types = read("Client","Assets/Scripts/FSPlay/GameEngine/Logic/Enumeration.cs").decode("utf-8-sig")
            first = types.index("public enum TaskTypes")
            enum = types[first:types.index("};",first)+2]
            first = source.index("public static bool IsQuestCompleted(")
            method = source[first:source.index("\n        }",first)+10]
            (folder / "Rule.cs").write_text("using FSPlay.KiemVu.Entities.Config; namespace FSPlay.KiemVu {"
                + enum + " static class Probe {\n" + method + "\n}}")
        if kind in ("journal","quests"):
            for xml in ("activity/activitylist.xml", "systemtasks.xml"):
                (folder / Path(xml).name).write_bytes(read("Client", "Assets/config/"+xml))
            with zipfile.ZipFile("out/http/v2/world.zip") as world:
                (folder / "journal.json").write_bytes(world.read("journal.json"))
        if kind == "gait":
            folder_name = "Assets/Scripts/FSPlay/KiemVu/Logic/"
            attrs = read("Client",folder_name+"Global/KTGlobal_RoleAttributes.cs").decode("utf-8-sig")
            manager = read("Client",folder_name+"KTLeaderMovingManager.cs").decode("utf-8-sig")
            first = manager.index("internal static bool ShouldWalk()")
            method = manager[first:manager.index(";",first)+1]
            constants = [line for line in attrs.splitlines() if "public const " in line and ("WalkRun" in line or "Attack" in line)]
            first = attrs.index("public static float MoveSpeedToFrameDuration(")
            duration = attrs[first:attrs.index("\n        }",first)+10]
            first = attrs.index("public static float AttackSpeedToFrameDuration(")
            duration += "\n" + attrs[first:attrs.index("\n        }",first)+10]
            constants.extend(line for line in attrs.splitlines() if "public const int Role" in line)
            for signature in ("int MoveSpeedToPixel(", "void RefreshOfficeRankEffect(", "void PlayRoleLevelUpEffect(",
                              "void PlayRoleAchievementUpEffect(", "long LastUseSkillTick"):
                first = attrs.index("public static " + signature)
                duration += "\n" + attrs[first:attrs.index("\n        }",first)+10]
            (folder / "Speed.cs").write_text("using FSPlay.KiemVu.Entities.Config; namespace FSPlay.KiemVu { static partial class KTGlobal {\n"
                + "\n".join(constants) + "\n" + duration + "\n}} partial class Probe {\n" + method + "\n}")
            enum_types(folder, ("Elemental",))
            loader = read("Client","Assets/Scripts/FSPlay/KiemVu/Loader/Loader_Item.cs").decode("utf-8-sig")
            arrays = [line for line in loader.splitlines() if "public static int[] g_n" in line and "Elemental.COUNT" in line]
            series = loader[loader.index("public static void LoadAccrueSeries("):]
            series = series[:series.index("#endregion")]
            names = ["string GetFactionName", "string GetFactionElementString",
                     "KiemVu.Entities.Enum.Elemental GetFactionElement", "bool g_IsConquer", "string GetElementString"]
            rules = []
            for name in names:
                first = attrs.index("public static " + name + "(")
                rules.append(attrs[first:attrs.index("\n        }", first)+10])
            (folder / "Factions.cs").write_text(
                "using static FSPlay.KiemVu.Entities.Enum; namespace FSPlay.KiemVu {"
                + "static class Reference {\n" + "\n".join(rules)
                + "\n} namespace Loader { static partial class Loader {\n"
                + "\n".join(arrays) + "\n" + series + "\n}}}")
        if kind=="quick":
            enum_types(folder, ("KE_EQUIP_POSITION","KE_EQUIP_WEAPON_CATEGORY"))
            root="Assets/Scripts/FSPlay/KiemVu/"
            skill=read("Client",root+"Logic/Global/KTGlobal_Skill.cs").decode("utf-8-sig")
            first=skill.index("public static readonly HashSet<int> ListNewbieAttackSkill")
            methods=skill[first:skill.index("#endregion",first)]
            item=read("Client",root+"Logic/Global/KTGlobal_Item.cs").decode("utf-8-sig")
            first=item.index("public static GoodsData GetEquipData(")
            methods+=item[first:item.index("\n        }",first)+10]
            ui=read("Client",root+"UI/Main/MainUI/BottomBar/SkillBar/UISkillBar.cs").decode("utf-8-sig")
            first=ui.index("public void RefreshSkillIcon()")
            slots=ui[first:ui.index("this.ItemToSkillButton(",first)]
            (folder/"Rules.cs").write_text("using System; using System.Linq; using System.Collections.Generic; "
                "using static FSPlay.KiemVu.Entities.Enum; namespace FSPlay.KiemVu { public static class KTGlobal {\n"
                +methods+"\n} public class Bar { public int[] skills=new int[10];\n"+slots+"\n}}}")
        if kind=="spells":
            from spells import FILES as spell_files
            (folder / "bullet.bin").write_bytes(read("Client", "Assets/config/skillactionset/bulletactionsetsound.xml"))
            for table in [*spell_files, "bulletconfig", "bulletactionset", "stateeffect"]:
                (folder/(table+".xml")).write_bytes(read("Client","Assets/config/"+table+".xml"))
        if kind=="effects":
            enum_types(folder,("BuffTargetType","BuffEffectType"))
            (folder / "buff.xml").write_bytes(read("Client","Assets/config/buff.xml"))
        if kind in ("magic","spells","effects"):
            (folder / "symbols.xml").write_bytes(read("Client","Assets/config/propertydictionary.xml"))
            util = read("Client","Assets/Scripts/FSPlay/KiemVu/Utils.cs").decode("utf-8-sig")
            first = util.index("public static string StringReplaceFirst(")
            (folder / "Utility.cs").write_text("namespace FSPlay.KiemVu { public static class Utils {\n"
                                             + util[first:util.index("\n        }",first)+10]+"\n}}")
        if kind in ("magic","spells"):
            from modifiers import source, formats
            import json
            enum_types(folder,("KE_STATE","Elemental","Sex","KE_EQUIP_WEAPON_CATEGORY") if kind=="spells" else ("KE_STATE",))
            def method(text,name):
                start = text.index(name)
                return text[start:text.index("\n        }",start)+10]
            (folder/"Detail.cs").write_text(source("Logic/Global/KTGlobal_MagicAttrib"))
            (folder/"Format.cs").write_text(
                "using System; using static FSPlay.KiemVu.Entities.Enum; namespace FSPlay.KiemVu {"
                + "public static partial class KTGlobal {"
                + method(source("Logic/Global/KTGlobal_Conversion"),"public static string AttributeToString(this int")
                + method(source("Logic/Global/KTGlobal_Skill"),"private static string GetSeriesStateText(")
                + "}}")
            helper = folder/"Utility.cs"
            helper.write_text("using System; "+helper.read_text()[:-2]+method(util,"public static float Truncate(")+"}}")
        if kind=="spells":
            skill = source("Logic/Global/KTGlobal_Skill")
            (folder/"element.xml").write_bytes(read("Client","Assets/config/element.xml"))
            first = skill.index("private static string GetSeriesText(")
            stop = skill.index("\n        }",skill.index("public static void ShowSkillItemInfo("))
            (folder/"faction.xml").write_bytes(read("Client","Assets/config/faction.xml"))
            (folder/"FactionXML.cs").write_text(source("Entities/Config/FactionXML"))
            (folder/"Info.cs").write_text(
                "using GameServer.KiemVu.Utilities; using FSPlay.KiemVu.Entities; using FSPlay.KiemVu.Entities.Config;"
                "using System; using System.Collections.Generic; using System.Text; using System.Linq;"
                "using static FSPlay.KiemVu.Entities.Config.EnchantSkill; using static FSPlay.KiemVu.Entities.Enum;"
                "namespace FSPlay.KiemVu { public static partial class KTGlobal {"
                + method(source("Logic/Global/KTGlobal_RoleAttributes"),"public static string GetElementString(")
                + method(source("Logic/Global/KTGlobal_Item"),"public static string GetWeaponKind(")
                + skill[first:stop+10].replace("private static string AnalysisPropertyInfo","public static string AnalysisPropertyInfo")
                + "}}")
        if kind == "pulse":
            original = read("Client", "Assets/Scripts/FSPlay/GameEngine/Scene/GScene_Leader.cs").decode("utf-8-sig")
            start = original.index("private long LastClientHearTicks")
            method = original[start:original.index("\n        }", start)+10]
            (folder / "Timing.cs").write_text("partial class Probe {\n" + method + "\n}")
        if kind in ("motion","geometry"):
            enum_types(folder, ("Direction","Direction16"))
        if kind == "motion":
            original = read("Client", "Assets/Scripts/FSPlay/KiemVu/KTMath.cs").decode("utf-8-sig")
            methods = []
            for name in ("Direction16 GetDirection16ByAngle360", "Vector2 Dir16ToDirVector",
                         "Direction GetDirectionByAngle360", "float GetAngle360WithXAxis",
                         "Vector2 FindPointInVectorWithDistance"):
                start = original.index("public static " + name + "(")
                methods.append(original[start:original.index("\n        }", start)+10])
            (folder / "Directions.cs").write_text(
                "using static FSPlay.KiemVu.Entities.Enum; partial class Probe {\n"
                + "\n".join(methods) + "\n}"
            )
        if kind == "stick":
            for component in STICK_SOURCES:
                (folder / Path(component).name).write_bytes(
                    read("Client", component)
                )
        if kind in ("contracts", "activities"):
            item_keys(folder)
        if kind == "visuals":
            from modifiers import source as read_model
            methods=[]
            for action,model in (("Character","CharacterActionSet"),("Monster","Monster"),("Bullet","Skill")):
                original=read_model("Loader/Loader_"+model)
                start=original.index("public static void Load"+action+"ActionSetSound(")
                methods.append(original[start:original.index("\n        }",start)+10])
                key = action.lower()
                directory="skill" if key=="bullet" else key
                path = f"Assets/config/{directory}actionset/{key}actionsetsound.xml"
                (folder/(key+".bin")).write_bytes(read("Client",path))
            (folder/"Audio.cs").write_text("namespace FSPlay.KiemVu.Loader { public static partial class Loader {"
                                           +"\n".join(methods)+"}}")
            (folder/"glow.xml").write_bytes(read("Client","Assets/config/weaponenhanceconfig.xml"))
            enum_types(folder, ("Elemental", "Sex"))
            for source in FILES:
                file = source + ".xml"
                (folder / Path(file).name).write_bytes(read("Client", "Assets/config/" + file))
            with zipfile.ZipFile("out/http/v2/world.zip") as world:
                (folder / "visuals.json").write_bytes(world.read("visuals.json"))
        if kind == "catalogs":
            for source in SOURCES:
                file = source + ".xml"
                (folder / Path(file).name).write_bytes(read("Client", "Assets/config/" + file))
            (folder / "setting.xml").write_bytes(read("Extension", SCENE + "MapSetting.xml"))
            with zipfile.ZipFile("out/http/v2/world.zip") as world:
                (folder / "tables.json").write_bytes(world.read("tables.json"))
        if kind == "graph":
            from modifiers import source
            logic = source("Logic/AutoPath/AutoPathManager_Logic")
            def block(signature):
                a = logic.index(signature)
                return logic[a:logic.index("\n        }",a)+10]
            parts = [block(key) for key in ("private enum EdgeAction","private static EdgeAction GetEdgeAction",
                                           "private static EdgeAction GetPortalWaitAction","private AutoPathXML.Node GetNextEdge")]
            constants = logic[logic.index("private const float TransferNpcArrivalDistance"):logic.index(";",logic.index("private const float OtherEdgeArrivalDistance"))+1]
            (folder/"Edges.cs").write_text(
                "using System.Linq; using System.Numerics; using FSPlay.KiemVu.Entities.Config;"
                "namespace FSPlay.KiemVu.Logic { public partial class AutoPathManager {"
                + constants + "\n".join(parts) + "}}")
            for file in ("MapConfig.xml", "AutoPath.xml"):
                (folder / Path(file).name).write_bytes(read("Client", "Assets/config/" + file.lower()))
            with zipfile.ZipFile("out/http/v2/world.zip") as world:
                (folder / "travel.json").write_bytes(world.read("travel.json"))
        if kind in ("routes", "journeys"):
            (folder / "land.bin").write_bytes(read("Extension", SCENE + "Obs.txt"))
            if kind == "journeys":
                scene_helpers(folder)
                (folder / "zones.bin").write_bytes(read("Extension", SCENE + "Blur.txt"))
        refs = "".join(
            f'<Reference Include="{lib}" HintPath="{lib}.dll"/>' for lib in libraries
        )
        for lib in libraries:
            (folder / f"{lib}.dll").write_bytes(
                read("Client", f"Assets/Plugins/ImportantDLLs/{lib}.dll")
            )
        (folder / "Reference.csproj").write_text(
            '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><OutputType>Exe</OutputType>'
            "<TargetFramework>net8.0</TargetFramework></PropertyGroup>"
            + ("<PropertyGroup><DefineConstants>DEVELOPMENT_BUILD;UNITY_WEBGL</DefineConstants></PropertyGroup>"
               if kind=="presentation" else "")
            + f"<ItemGroup>{refs}</ItemGroup></Project>"
        )
        (folder / "NuGet.Config").write_text(
            "<configuration><packageSources><clear/></packageSources></configuration>"
        )
        for source in sources:
            (folder / Path(source).name).write_bytes(read("Client", "Assets/Scripts/" + source))
        shutil.copy(f"scripts/reference/{kind.title()}.cs", folder)
        subprocess.run(
            ["dotnet", "build", "--nologo", "-c", "Release"], cwd=folder, check=True
        )
        path = folder / f"{kind}.jsonl"
        with path.open("wb") as output:
            subprocess.run(
                ["dotnet", "bin/Release/net8.0/Reference.dll"],
                cwd=folder,
                stdout=output,
                check=True,
            )
        count = len(path.read_bytes().splitlines())
        print("Reference", CLIENT, count, "cases", flush=True)
        if kind == "contracts":
            import json
            from activity_xml import decode
            checked = 0
            for row in map(json.loads, path.read_text().splitlines()):
                cfg = row["config"]
                if cfg:
                    actual = json.loads(json.dumps(decode(cfg["xml"])))
                    assert actual == cfg["fields"], (row["name"],actual,cfg["fields"])
                    checked += 1
            assert checked == 28
            print("PASS activity XML",checked)
        if kind == "numbers":
            import json
            with zipfile.ZipFile("out/http/v2/world.zip") as world:
                codes = json.loads(world.read("codes.json"))
            assert codes == json.loads((folder / "codes.json").read_text())
            print("PASS enums",len(codes),sum(map(len,codes.values())))
        if kind == "lifetime":
            import json
            from field_actors import action_name, optional_stand, sources as actor_sources

            folder = "Resources/MonsterActionSet/passerby129"
            for motion in ("NormalStand1", "FightStand"):
                base = f"{folder}/{motion}"
                variants = {base+"_0.unity3d"}
                assert action_name(folder, motion, variants) == motion+"_0"
                variants.add(base+".unity3d")
                assert action_name(folder, motion, variants) == motion
                assert optional_stand(base+"_0.unity3d")
                assert optional_stand(base+".unity3d")
            assert not optional_stand(folder+"/NormalRun.unity3d")
            assert not optional_stand("Maps/Minimap.unity3d")
            assert action_name("Resources/MonsterActionSet/other", "NormalStand1", set()) == "NormalStand1"

            for line in path.read_bytes().splitlines():
                row = json.loads(line)
                assert action_name(row["dir"], row["clip"], row["files"]) == row["selected"]
                assert optional_stand(row["path"]) == row["optional"]
            resources, groups = actor_sources()
            assert groups["passerby129"][0] and list(resources.values()).count("passerby129")==12
        if kind == "goods":
            import json
            with zipfile.ZipFile("out/http/v2/world.zip") as world:
                items = json.loads(world.read("items.json"))
                upgrades = json.loads(world.read("upgrades.json"))
            reference = json.loads((folder / "upgrades.json").read_text())
            for key, values in reference.items():
                assert upgrades[key] == values, key
            with path.open() as lines:
                for line in lines:
                    row = json.loads(line)
                    item = items.pop(str(row["ItemID"]))
                    assert set(item) == {k for k,v in row.items() if v is not None}, (row["ItemID"],set(row)^set(item))
                    for key,value in item.items():
                        assert row[key] == value, (row["ItemID"], key)
            assert not items and count==total
            print("PASS", label, count)
            path = folder / "equipment.jsonl"
            kind, label, total = "equipment","equipment",13081
            count = len(path.read_bytes().splitlines())
        if kind == "layers":
            import json
            from body_sets import pieces, layers, position
            actions = layers()
            with path.open() as lines:
                actual = json.loads(json.dumps(pieces()))
                assert actual == json.loads(next(lines))
                for line in lines:
                    row = json.loads(line)
                    group = actions[("Male","Female")[row["sex"]]]
                    assert [position(group,row["name"],row["frame"],row["dir"],p)
                            for p in range(14)] == row["result"]
            assert total == count
            print("PASS",label,count)
            return
        if kind == "spells":
            import json
            from spells import check_spells, check_loader
            with zipfile.ZipFile("out/http/v2/world.zip") as world:
                book = json.loads(world.read("spells.json"))
                check_loader(folder, book, json.loads(world.read("visuals.json")))
            samples = check_spells(path,book)
            assert count==total
            print("PASS",label,count)
            path.write_text("\n".join(json.dumps(row) for row in samples))
            label, count, total = "skill lookup", len(samples), 2078
        if kind=="effects":
            import json
            with zipfile.ZipFile("out/http/v2/world.zip") as world:
                data = json.loads(world.read("effects.json"))
            assert data["buffs"]==json.loads(path.read_text())
            assert count==total
            print("PASS",label,count)
            return
        if kind == "magic":
            import json
            with zipfile.ZipFile("out/http/v2/world.zip") as world:
                compiled = json.loads(world.read("symbols.json"))
            expected = {**json.loads((folder / "symbols.json").read_text()), **formats()}
            assert compiled == expected
            (folder / "formats.json").write_text(json.dumps(compiled))
        # Isolate the gameplay checks previously run in one process before
        # comparing the 48 role packets. Each group retains the same deadline.
        # Luật form nằm trong src/flow, app/check.gd không được gọi vào đó.
        script = "scripts/test_flow_rules.gd" if kind == "validation" else "client/app/check.gd"

        def run_check(option, argument):
            try:
                return subprocess.run(
                    [os.environ["G"], "--headless", "--path", "client", "--quit-after", "600",
                     "--script", os.path.abspath(script), "--", option, str(argument)],
                    capture_output=True, text=True, timeout=30,
                )
            except subprocess.TimeoutExpired as exc:
                print(((exc.stdout or b"")+(exc.stderr or b"")).decode(errors="replace")[-2000:], flush=True)
                raise

        if kind == "updates":
            for group in ("account", "world", "gear", "panels"):
                part = run_check("--update-group", group)
                print(part.stdout+part.stderr, end="", flush=True)
                if part.returncode or part.stderr or f"PASS update group {group}" not in part.stdout.splitlines():
                    raise SystemExit(f"update group {group} failed")
        result = run_check("--"+kind, path)
        if kind == "archive":
            for original in folder.glob("input*.zip"):
                if original.name.endswith(".stage.zip"):
                    continue
                with zipfile.ZipFile(original) as source, zipfile.ZipFile(str(original)+".stage.zip") as copy:
                    expected = {name.replace("\\","/"):source.read(name)
                                for name in source.namelist() if name.endswith(".unity3d")}
                    assert {info.filename for info in copy.infolist() if not info.is_dir()}==set(expected)
                    assert all(copy.read(key)==value for key,value in expected.items())
        print(result.stdout + result.stderr, end="")
        if (
            count != total
            or result.returncode
            or result.stderr
            or f"PASS {label} {count}" not in result.stdout.splitlines()
        ):
            raise SystemExit(f"{kind} comparison failed")


if __name__ == "__main__":
    compare("tiles", "map windows", 980, [])
    compare("validation", "form rules", 365, ["FSPlay/KiemVu/KTFormValidation.cs"])
    compare("roster", "role selection", 32, [])
    compare("vitals", "role vitals", 200, [])
    compare("speech","voice samples",1024,["FSPlay/KiemVu/Logic/Global/KTGlobal_Audio.cs"])
    compare("pcm","PCM samples",384,["FSPlay/KiemVu/Loader/BrowserPcmAudio.cs"])
    compare("archive","zip files",96,[])
    compare("numbers", "numeric helpers", 384, NUMBER_SOURCES)
    compare("lifetime", "bundle requests", 480, [
        f"FSPlay/KiemVu/Loader/Manager/{name}.cs"
        for name in ["BundleRequestLifetime", "WebGLMonsterBundleNames"]
    ])
    compare("timers", "frame timers", 288, [
        "FSPlay/KiemVu/Utilities/TTMonoBehaviour.cs",
        "FSPlay/KiemVu/Utilities/Threading/KTTimerManager.cs",
    ])
    compare("algorithms", "algorithm helpers", 512, [
        f"FSPlay/KiemVu/Utilities/Algorithms/{name}.cs"
        for name in ["DoubleEndedQueue", "AlgebraicExpression", "AStarWithBFSPathFinder"]
    ])
    compare("conversions", "map and value conversions", 670, ["FSPlay/KiemVu/Logic/Global/KTGlobal_Conversion.cs"])
    compare("conditions", "sprite states", 4238, [])
    compare("formatting", "UI formatting", 115, [])
    compare("history", "session history", 96, [
        "FSPlay/GameEngine/"+file+".cs" for file in ("Data/GData","Network/Session","Network/GameInstance")
    ])
    compare("windows", "Windows resources", 6, ["FSPlay/KiemVu/Utilities/KTCrypto.cs"])
    compare("versions", "release XML", 216, [
        "FSPlay/KiemVu/Entities/System/GameInfo.cs", "FSPlay/KiemVu/Entities/System/UpdateFiles.cs"
    ])
    compare("updates", "role updates", 48, [])
    compare("gait", "gait", 488, [])
    compare("quick","quick slots",1080,[])
    compare("effects","status definitions",1,["FSPlay/KiemVu/"+name+".cs" for name in
            ("Entities/KMagicAttrib","Utilities/PropertyDictionary","Entities/Config/BuffXML","Loader/Loader_Buff")])
    compare("spells","skill tables",2007,["FSPlay/KiemVu/"+name+".cs" for name in
            ("Entities/KMagicAttrib","Utilities/PropertyDictionary","Entities/Config/SkillDataEx",
             "Entities/Config/AutoSkill","Entities/Config/EnchantSkill","Entities/Config/SkillConfigAttribute",
             "Loader/Loader","Loader/Loader_Skill","Entities/Config/BulletConfig","Entities/Config/BulletActionSetXML",
             "Entities/ActionSet/Bullet/BulletActionSetSound","Entities/Config/StateEffectXML")])
    compare("magic","attributes",500,["FSPlay/KiemVu/Entities/KMagicAttrib.cs","FSPlay/KiemVu/Utilities/PropertyDictionary.cs"])
    compare("presentation","load event order",24,["FSPlay/LoadPerformance.cs"])
    compare("visits", "server visits", 144, VISIT_SOURCES, ["ClientTools", "zlib.net"])
    compare("routing", "server routes", 96, ROUTE_SOURCES, ["ClientTools", "zlib.net"])
    compare("pulse", "heartbeat", 18, [])
    compare("dispatch","scene timers",600,["FSPlay/GameEngine/SilverLight/DispatcherTimer.cs",
        "FSPlay/GameEngine/SilverLight/DispatcherTimerDriver.cs"])
    compare("geometry", "world geometry", 304, ["FSPlay/KiemVu/KTMath.cs"])
    compare("motion", "movement directions", 2470, [])
    compare("stick", "floating stick", 966, [])
    compare("points", "coordinates", 361, ["FSPlay/Drawing/Point.cs", "FSPlay/Drawing/PointF.cs"])
    sdk = "FSPlay/KiemVu/Network/Data/SDKProtobuf/"
    compare(
        "accounts", "account contracts", 100,
        ["Server/Data/VerifySIDData.cs", "Server/Data/ServerListDataEx.cs", sdk + "LoginRep.cs",
         sdk + "RegisterRep.cs", sdk + "ChangePasswordModel.cs"],
        ["ClientTools", "zlib.net"],
    )

    # Compare the reviewed wire models, including the four earlier SDK types.
    # Tracking can switch to UI evidence as a module matures. Keep its wire tests.
    models = Path("scripts/reference/contracts.txt").read_text().splitlines()
    compare("contracts", "contracts", 700, models, ["ClientTools", "zlib.net"])
    compare("activities", "activities", 160, models, ["ClientTools", "zlib.net"])

    routes = [
        "FSPlay/Drawing/Point.cs", "FSPlay/Drawing/PointF.cs",
        "FSPlay/KiemVu/Utilities/Algorithms/LineSmoother.cs",
        "Server/Tools/AStarEx/ANode.cs", "Server/Tools/AStarEx/MathUtilX.cs",
        *("Server/Tools/AStar/" + file + ".cs" for file in (
            "IPathFinder", "PathFinder", "PathFinderFast", "PathPoint", "PriorityQueueB"
        )),
    ]
    compare("routes", "routes", 1164, routes)
    compare("journeys", "journeys", 220, routes + [
        "FSPlay/GameEngine/Scene/GScene_AutoFindRoad.cs",
        "FSPlay/GameEngine/Scene/GScene_Moving.cs",
    ])
    compare("direct", "direct", 893, [
        "Server/Data/ProtoUtil.cs",
        "FSPlay/KiemVu/Network/Data/Role/CSPropAddPoint.cs",
        "FSPlay/KiemVu/Network/Data/Item/SCModGoods.cs",
        "FSPlay/KiemVu/Network/Data/Item/SC_SprUseGoods.cs",
    ], ["ClientTools", "zlib.net"])

    compare("weighted","weighted paths",384,["FSPlay/Drawing/Point.cs","FSPlay/Drawing/PointF.cs","Server/Tools/AStarEx/MathUtilX.cs"]+["Server/Tools/AStar/"+name+".cs" for name in ("PathFinder","IPathFinder","PathPoint","PriorityQueueB")])
    compare("incoming","packet dispatch",692,["FSPlay/GameEngine/Network/TCPCmdHandler.cs"])
    compare("legacy","alternate paths",420,["Server/Tools/AStarEx/"+name+".cs" for name in ("ANode","NodeGrid","BinaryStack","AStar")])
    compare("graph", "graph", 360, [
        "FSPlay/KiemVu/" + path + ".cs" for path in (
            "Loader/Loader_AutoPath", "Entities/Config/AutoPathXML",
            "Utilities/Algorithms/BinaryTree", "Utilities/Algorithms/Dijkstra",
            "Logic/AutoPath/AutoPathManager",
        )
    ])

    base = "FSPlay/KiemVu/"
    compare("catalogs", "catalogs", 10, [
        *(base + "Entities/Config/" + name + ".cs" for name in (
            "Map", "WorldMapXML", "ColonyMapXML", "CrossServerMapXML", "ReputeXML",
            "OfficeTitleXML", "MantleTitleXML", "KTitleXML", "LifeSkillDef"
        )),
        *(base + "Loader/Loader_" + name + ".cs" for name in ("Map","Title","Repute","LifeSkill"))
    ])

    compare("goods", "item definitions", 13015, [base + "Entities/Config/"+name+".cs" for name in ("ItemDef","ItemValueDef","EquipRefineXML","MagicAttribLevel","SuiteActiveProp","CharacterActionSetXML","ReputeXML","MantleTitleXML","FactionXML","ElementXML")]
            + [base+"Entities/KMagicAttrib.cs",base+"Utilities/PropertyDictionary.cs"])
    compare("layers", "character layers", 26369, [
        base + "Entities/Config/CharacterActionSetXML.cs",
        base + "Entities/ActionSet/Character/CharacterActionSetLayerSort.cs"])
    compare("quests", "quest rules", 4500, [
        base + "Entities/Config/TaskDataXML.cs", base + "Loader/Loader_Quest.cs"])
    compare("journal", "journal", 12962, [
        *(base + "Entities/Config/" + name + ".cs" for name in (
            "ActivityXML","TaskDataXML","KTSeashellCircle","PlayerPrayXML")),
        base + "Loader/Loader_Quest.cs",base + "Loader/Loader_Activity.cs"
    ])
    compare("visuals", "visuals", 11, [
        base+"Loader/Loader_Activity.cs", base+"Entities/Config/ActivityXML.cs",
        base+"Loader/Loader.cs", base+"Loader/Loader_WeaponEnhanceEffect.cs",
        base+"Entities/Config/WeaponEnhanceConfigXML.cs",base+"Entities/ActionSet/Bullet/BulletActionSetSound.cs",
        base+"Entities/ActionSet/Monster/MonsterActionSetSound.cs",
        *(base + "Entities/Config/" + name + ".cs" for name in (
            "RoleAvartaXML", "FactionXML", "StateEffectXML", "ElementXML", "PlayerPrayXML",
            "KTSeashellCircle", "MonsterActionSetXML", "BulletConfig", "BulletActionSetXML"
        )),
        base + "Entities/Object/Other/ElementData.cs",
        *(base + "Loader/Loader_" + name + ".cs" for name in ("Character","Effect","Series"))
    ])
