global using Assets.Scripts.FSPlay.KiemVu.Entities.Config;
using System.Collections.Generic;
using System.Linq;
using FSPlay.KiemVu;
using static FSPlay.KiemVu.Entities.Enum;
using System;
using System.IO;
using System.Xml.Linq;
using System.Text.Json;
using FSPlay.KiemVu.Loader;
using FSPlay.KiemVu.Entities.Config;
using UnityEngine;
static IEnumerable<object> SplitCases() {
    foreach (var id in Enumerable.Range(183,12).Concat(new [] {3172,3737}))
    foreach (var level in new[] {0,8,10,12,14,16})
    foreach (var percent in new[] {0,35,50,80,95,100})
    foreach (var binding in new[] {0,1}) {
        var item = new GoodsData {GoodsID=id,Binding=binding,Forge_level=level};
        var result = id<200 ?
            KTGlobal.GetCrystalStonesBySplitingHighLevelCrystalStone(item,percent/100f):
            KTGlobal.GetCrystalStonesBySplitingEquip(item,percent/100f);
        yield return new {id,level,percent,binding,ids=result.Select(x=>x.ItemID).ToArray()};
    }
}

static IEnumerable<object> Cases() {
    foreach (var a in Enumerable.Range(183,12))
    foreach (var b in Enumerable.Range(183,12))
    foreach (var bound in new[] {false,true})
    foreach (var binding in new[] {0,1}) {
        var input = new List<GoodsData>() {
            new GoodsData {GoodsID=a,Binding=binding}, new GoodsData {GoodsID=b}
        };
        var r = KTGlobal.GetComposeCrystalStonesProduct(input,bound);
        yield return new {a,b,bound,binding,fee=r.nFee,low=r.nItemMinLevel?.ItemID??-1,
            high=r.nItemMaxLevel?.ItemID??-1,lo=r.nMinLevelRate,hi=r.nMaxLevelRate};
    }
}

static IEnumerable<object> ForgeCases() {
    var recipes = Loader.EquipRefineRecipes.GroupBy(x=>Loader.Items[x.SourceEquipID].DetailType);
    foreach (var group in recipes) {
        var recipe = group.First();
        var source = Loader.Items[recipe.SourceEquipID];
        var product = Loader.Items[recipe.ProductEquipID];
        foreach (var level in Enumerable.Range(0,17))
        foreach (var ids in new int[][] {new int[0],new[]{183},new[]{183,189,194}}) {
            var stones = ids.Select(id=>new GoodsData { GoodsID=id }).ToList();
            var gear = new GoodsData { GoodsID=source.ItemID,Forge_level=level };
            var refined = new GoodsData { GoodsID=product.ItemID,Forge_level=level };
            var next = level<KTGlobal.CalculateEquipMaxEnhanceLevel(product)
                ? KTGlobal.GetEquipEnhanceRequirement(stones,refined) : null;
            yield return new {source=source.ItemID,book=recipe.RecipeItemID,product=product.ItemID,
                level,ids,fee=KTGlobal.CalcRefineMoney(gear),rate=KTGlobal.CalculateRefineRate(gear,stones),next};
        }
    }
}

static string[] Parts(int id,int sex) => new[] {
    KTGlobal.GetArmorResByID(id,sex),KTGlobal.GetWeaponResByID(id,sex),KTGlobal.GetHelmResByID(id,sex),
    KTGlobal.GetMantleResByID(id,sex),KTGlobal.GetHorseResByID(id)
};

Loader.CharacterActionSetXML = CharacterActionSetXML.Parse(XElement.Load("parts.xml"));
Loader.LoadItems(new AssetBundle());
foreach (var item in Loader.Items.Values)
    Console.WriteLine(JsonSerializer.Serialize(item));
Loader.LoadSignetExp(XElement.Load("extra0.xml"));
Loader.LoadEquipRefine(XElement.Load("extra1.xml"));
Loader.LoadItemValue(XElement.Load("extra2.xml"));
File.WriteAllText("upgrades.json",JsonSerializer.Serialize(new {
    levels = Loader.SignetExps, recipes = Loader.EquipRefineRecipes, values = Loader.ItemValues,
    modifiers = Loader.MagicAttribLevels, sets = Loader.SuiteActiveProps
}));
IEnumerable<object> SetCases() {
    var role = Global.Data.RoleData;
    var ornaments = Loader.Items.Values.Where(x=>x.ListEnhance?.Any(v=>v.EnhMAName=="active_all_ornament")==true).ToArray();
    int index = 0;
    foreach (var group in Loader.Items.Values.Where(x=>x.SuiteID>0).GroupBy(x=>x.SuiteID)) {
        var ids = group.Select(x=>x.ItemID).ToArray();
        foreach (int slot in new[]{-1,0,1,2,3,4,5,6,7,8,9,99,100,103}) {
            var rows = role.GoodsDataList = new();
            void Add(int id,int pos) => rows.Add(new GoodsData {GoodsID=id,Using=pos,Series=rows.Count%5+1});
            Add(-1,0);
            Add(100,0);
            Add(ids[0],slot);
            Add(ids[^1],slot);
            Add(ids[0],99);
            Add(ids[0],100);
            Add(ornaments[index++ % ornaments.Length].ItemID,slot);
            yield return new {
                id = group.Key,
                owned = rows.Select(x=>new[]{x.GoodsID,x.Using,x.Series}),
                count = KTGlobal.CountAllSuiteID(group.Key),
                description = KTGlobal.InitActiveSuite(group.First()),
                unlock = KTGlobal.IsActive_all_ornament(),
                active = Enumerable.Range(0,10).Select(pos=>KTGlobal.GetActiveSuteIDByPos(group.Key,pos)),
                series = Enumerable.Range(0,13).Select(KTGlobal.GetItemSeriesByPostion)
            };
        }
    }
}
IEnumerable<object> SignetCases() {
    int cap = Loader.SignetExps.Keys.Max();
    foreach (var (level, tier) in Loader.SignetExps)
        foreach (int stones in new[]{0,1,100,1000}) {
            int xp = stones==1 ? Math.Max(0,tier.UpgardeExp-10) : 0;
            int next=0, rest=0;
            try {
                KTGlobal.CalculateSignetEnhance(stones,level,xp,out next,out rest);
            } catch (KeyNotFoundException) when (next==cap+1 && Loader.SignetExps[cap].UpgardeExp==0) {
                // Distinguish the reference's out-of-table read from a valid projection.
                next=-1;
            }
            yield return new {level,stones,xp,next,rest};
        }
}
IEnumerable<object> MantleCases() {
    foreach (var item in Loader.Items.Values.Where(x=>x.IsEquip && x.DetailType==17))
        foreach (int days in new[]{1,18,19,20,29,30}) {
            // Half a day of slack keeps both time samples in the same day bucket.
            var row = new GoodsData { GoodsID=item.ItemID, Binding=1,
                Endtime=DateTime.Now.AddDays(days+0.5).ToString("O") };
            yield return new {id=item.ItemID,days,
                allowed=KTGlobal.IsEquipAbleToRefineIntoFS(row),
                count=KTGlobal.CalculateTotalFSByRefiningEquip(row)};
        }
}

var elements = ElementXML.Parse(XElement.Load("element.xml"));
Loader.Elements = new() {
    [Elemental.METAL] = new(elements.Metal.Name), [Elemental.WOOD] = new(elements.Wood.Name),
    [Elemental.WATER] = new(elements.Water.Name), [Elemental.FIRE] = new(elements.Fire.Name),
    [Elemental.EARTH] = new(elements.Earth.Name)
};
IEnumerable<object> CardCases() {
    foreach(var group in Loader.Items.Values.Where(x=>x.IsEquip).GroupBy(x=>x.DetailType)) {
        var item=group.First();
        foreach(int series in new[]{-1,0,1,2,3,4,5,6}) {
            var row=KTGlobal.CreateItemPreview(item);
            row.Series=series;
            yield return new {id=item.ItemID,series,name=KTGlobal.GetItemName(item.ItemID),
                link=KTGlobal.GetItemDescInfoStringForChat(row),recommend=KTGlobal.GetRecommendSeriesText(row)};
        }
    }
}
IEnumerable<object> CaptionCases() {
    var role = Global.Data.RoleData;
    foreach(var node in XElement.Load("faction.xml").Elements("Faction")) {
        var school = FactionXML.Parse(node);
        Loader.Factions[school.ID] = school;
    }
    var seen = new HashSet<string>();
    foreach(var item in Loader.Items.Values.Where(x=>x.IsEquip && x.ListReqProp!=null)) {
        if(!seen.Add(JsonSerializer.Serialize(item.ListReqProp))) continue;
        foreach(var sex in new[]{0,1}) {
            role.RoleSex = sex;
            role.Level = sex==0 ? 1 : 150;
            role.FactionID = sex==0 ? -1 : 3;
            role.SubID = 2;
            yield return new { id=item.ItemID,sex,text=KTGlobal.BuildEquipRequiration(item.ListReqProp) };
        }
    }
    foreach(var school in Loader.Factions.Values)
        foreach(var route in school.Subs.Values)
            foreach(var element in new[]{1,2,3,4,5}) {
                role.FactionID = school.ID;
                role.SubID = route.ID;
                yield return new { school=school.ID,route=route.ID,element,text=KTGlobal.BuildEquipRequiration(new(){
                    new(){ReqPropType=6,ReqPropValue=(short)school.ID},
                    new(){ReqPropType=1,ReqPropValue=(short)route.ID},
                    new(){ReqPropType=7,ReqPropValue=(short)element}
                })};
            }
    Loader.Factions.Clear();
}
IEnumerable<object> EngravingCases() {
    var item = Loader.Items.Values.First(x=>KTGlobal.IsSignet(x.ItemID));
    var panel = new SignetPanel();
    foreach(int element in Enumerable.Range(0,6))
    foreach(string raw in new[]{"1|4", " 7 |\t12 ", "2|bad", "2|2147483648", "2147483648|1",
        "2|-2147483649", "1| 00002 |extra", "\u00a02|4", "+3|+1", "4", "", "0000000000000000000000000000000000002|1"})
    foreach(int side in new[]{0,1}) {
        string a = side==0?raw:"7|12", b = side==1?raw:"12|0";
        var row = new GoodsData { GoodsID=item.ItemID, Series=element,
            OtherParams = new() {{ItemPramenter.Pram_1,a},{ItemPramenter.Pram_2,b}} };
        panel.UI_SignetBox.Data = row;
        var readable = panel.GetSignetInfo(side,out int level,out int xp);
        yield return new {id=item.ItemID,element,a,b,side,readable,level,xp,
            value=KTGlobal.StarCalculation(row)?.Value,
            description=KTGlobal.InitSignetProperty(row,item)};
    }
}
IEnumerable<object> TooltipCases() {
    GameServer.KiemVu.Utilities.PropertyDefine.Parse(XElement.Load("symbols.xml"));
    static List<int> Offsets(int n) => Enumerable.Range(0,n*3).Select(i=>(i%5)-1).ToList();
    var role = Global.Data.RoleData;
    role.GoodsDataList = new();
    role.FactionID = -1;
    var groups = Loader.Items.Values.Where(x=>x.IsEquip && x.DetailType is >=1 and <=12)
        .GroupBy(x=>(x.DetailType,x.ListBasicProp?.Count,x.HiddenProp?.Count,x.GreenProp?.Count,x.ListEnhance?.Count));
    foreach(var group in groups)
    foreach(var item in new[]{group.First(),group.Last()}.Distinct())
    foreach(bool rolled in new[]{false,true}) {
        int id = item.ItemID, element = 1+(id%5), forge = rolled ? 3 : 0;
        var sample = new ItemGenByteData {
            BasicPropCount=item.ListBasicProp?.Count??0,GreenPropCount=item.GreenProp?.Count??0,
            HiddenProbsCount=item.HiddenProp?.Count??0
        };
        sample.BasicPropValue = Offsets(sample.BasicPropCount);
        sample.GreenPropValue = Offsets(sample.GreenPropCount);
        sample.HiddenProbsValue = Offsets(sample.HiddenProbsCount);
        var payload = rolled?Convert.ToBase64String(JsonSerializer.SerializeToUtf8Bytes(sample)):"";
        var row = new GoodsData {GoodsID=id,Series=element,Forge_level=forge};
        bool mount = item.DetailType==12;
        yield return new {id,element,forge,rolled,sample,mount,
            attrs=mount ? KTGlobal.InitHorseProperty(item,payload,element) :
                KTGlobal.InitEquipBaseAttributes(payload,item,element,forge)
                +KTGlobal.InitEquipHiddenProbs(payload,item,element,forge),
            enhance=KTGlobal.InitEquipEnhance(row,item)};
    }
}
IEnumerable<object> ShopCases() {
    var role = Global.Data.RoleData;
    Loader.Reputes = Repute.Parse(XElement.Load("repute.xml"));
    Loader.MantleTitles = XElement.Load("mantletitle.xml").Elements("Title").Select(MantleTitleXML.Parse).ToList();
    foreach (var camp in Loader.Reputes.Camp)
        foreach (var group in camp.Class)
            foreach (var level in group.Level) {
                int id = camp.Id*100+group.Id;
                var offer = new ShopItem(id,level.Id,1);
                foreach (int standing in new[]{-1,level.Id-1,level.Id}) {
                    role.Repute.Clear();
                    if (standing>=0) role.Repute.Add(new ReputeInfo(id,standing));
                    yield return new { id,rank=level.Id,standing,text=KTGlobal.GetShopItemRequiration(offer) };
                }
            }
    for (int i=0;i<Loader.MantleTitles.Count;i++)
        foreach (var offset in new[]{-1,0,1}) {
            long amount = Loader.MantleTitles[i].RoleValue*10000L+offset;
            role.TotalValue = amount;
            var offer = new ShopItem(999999,1,i+1);
            yield return new { amount, honor=i+1,text=KTGlobal.GetShopItemRequiration(offer) };
        }
    role.TotalValue = 0;
    role.Repute.Clear();
}
using var output = new StreamWriter("equipment.jsonl");
for (int a = -1; a <= 6; a++)
    for (int b = -1; b <= 6; b++)
        output.WriteLine(JsonSerializer.Serialize(new {
            a,b, feeds = Loader.g_IsAccrue(a,b), defeats = Loader.g_IsConquer(a,b),
            fedBy = Loader.g_InternalIsAccrueConquer(Loader.g_nAccruedSeries,a,b),
            defeatedBy = Loader.g_InternalIsAccrueConquer(Loader.g_nConqueredSeries,a,b)
        }));
output.WriteLine(JsonSerializer.Serialize(new {
    positions = Enumerable.Range(-1,27).Select(i=>new {
        id=i, weapon=KTGlobal.GetWeaponKind(i),
        position=KTGlobal.GetEquipPositionString((KE_EQUIP_POSITION)i),
        detail=KTGlobal.GetEquipTypeString((KE_ITEM_EQUIP_DETAILTYPE)i),
        slot=(int)KTGlobal.GetEquipPositionByEquipType((KE_ITEM_EQUIP_DETAILTYPE)i)
    }),
    captions = CaptionCases(), engravings = EngravingCases(), shop = ShopCases(), descriptions = TooltipCases(), mantles = MantleCases(), signets = SignetCases(), suites = SetCases(), cards = CardCases(), panels = PanelCases.Run(), crystals = Cases(), splits = SplitCases(), forge = ForgeCases(),
    slots = Loader.g_anEquipPos, pairs = Loader.g_anEquipActive,
    fallback = new[] {Parts(-1,0),Parts(-1,1)},label = Loader.Items[100].ToString()
}));

var role = Global.Data.RoleData;
var ownership = new List<bool>();
foreach (var counts in new int[][] { null, Array.Empty<int>(), new[]{0}, new[]{-1}, new[]{-1,1}, new[]{0,2} }) {
    role.GoodsDataList = counts?.Select(n=>new GoodsData { GoodsID=100,GCount=n }).ToList();
    ownership.Add(KTGlobal.HaveItem(100));
}
role.GoodsDataList = new List<GoodsData>();
for (int index = 0; index < 40; index++)
    role.GoodsDataList.Add(new GoodsData { Id=index+1, GoodsID=100, Using=index%20-1, GCount=index+1 });
var worn = KTGlobal.GetEquips(role);
var tiny = new RoleDataMini { WeaponID=100, WeaponEnhanceLevel=4, WeaponSeries=2 };
var weapon = KTGlobal.GetWeaponData(tiny);
output.WriteLine(JsonSerializer.Serialize(new {
    ownership, count = KTGlobal.GetItemCountInBag(100),
    first = Enumerable.Range(0,19).Select(i=>KTGlobal.GetEquipData(role,(KE_EQUIP_POSITION)i)?.Id ?? -1),
    worn = worn.ToDictionary(e=>(int)e.Key,e=>e.Value.Id),
    weapon = new [] {weapon.GoodsID,weapon.Forge_level,weapon.Series,weapon.GCount}
}));
Loader.Factions[3]=new() {ID=3,Elemental=(Elemental)4};
foreach (var item in Loader.Items.Values) {
    var row = new GoodsData { GoodsID=item.ItemID, Forge_level=item.ItemID%17,
        OtherParams = new() {{ItemPramenter.Pram_1,"7|12"},{ItemPramenter.Pram_2,"12|0"}} };
    var preview=KTGlobal.CreateItemPreview(item);
    var allowed=new List<bool?>();
    foreach (int id in new[]{-1,3}) {
        role.FactionID=id;
        role.SubID=2;
        role.Level=id==-1?1:90;
        role.RoleSex=id==-1?0:1;
        try { allowed.Add(KTGlobal.IsCanUseEquip(row)); }
        catch (NullReferenceException) when (item.IsEquip && item.ListReqProp==null) {
            // Preserve the exception as a distinct outcome in the reference data.
            allowed.Add(null);
        }
    }
    var stars = item.IsEquip ? KTGlobal.StarCalculation(row) : null;
    var wealth = ((stars?.Value ?? 0) / 10000f).ToString(System.Globalization.CultureInfo.InvariantCulture);
    if (!wealth.Contains('.')) wealth += ".";
    wealth = wealth.PadRight(wealth.IndexOf('.') + 5, '0');
    output.WriteLine(JsonSerializer.Serialize(new {
        id = item.ItemID, usable = KTGlobal.IsItemCanUse(item.ItemID),
        sale = new[]{KTGlobal.IsCanBeSold(new GoodsData {GoodsID=item.ItemID}),
                     KTGlobal.IsCanBeSold(new GoodsData {GoodsID=item.ItemID,Forge_level=1})},
        coupon = KTGlobal.IsDiscountCoupon(item.ItemID), equip = KTGlobal.IsEquip(item.ItemID),
        refined = KTGlobal.IsRefinedEquip(item), enhanceable = KTGlobal.CanEquipEnhance(item),
        label = KTGlobal.GetItemName(row), basic = KTGlobal.GetItemName(row,false),
        color=KTGlobal.GetItemColor(row).Hex,allowed,series=KTGlobal.GetRecommendSeries(item),
        preview=new[]{preview.GoodsID,preview.Series,preview.Strong,preview.GCount},
        parts = new[] {Parts(item.ItemID,0),Parts(item.ItemID,1)},
        glow = stars==null ? 0 : KTGlobal.GetWeaponEnhanceType(row),
        stars, wealth,
        limit = KTGlobal.CalculateEquipMaxEnhanceLevel(item)
    }));

}
static class KTDebug { public static void LogError(string text) {} }
record Color(string Hex) {
    public static readonly Color white = new("#ffffff");
}
static class ColorUtility {
    public static string ToHtmlStringRGB(Color color) => color.Hex.TrimStart('#');
    public static bool TryParseHtmlString(string text, out Color color) {
        color = new(text);
        return true;
    }
}
namespace UnityEngine { public class AssetBundle {} }
namespace FSPlay.KiemVu.Loader {
    public static partial class Loader {
        internal static Dictionary<int,FactionXML> Factions = new();
        public static CharacterActionSetXML CharacterActionSetXML;
        internal static Dictionary<Elemental,Entities.Object.ElementData> Elements;
        internal static Repute Reputes;
        internal static List<MantleTitleXML> MantleTitles;
    }
    static class ResourceLoader {
        public static XElement LoadXMLFromBundle(AssetBundle bundle,string path) => XElement.Load(path);
    }
}

namespace FSPlay.KiemVu.Entities.Object { record ElementData(string Name); }
class GoodsData {
    public int Strong;
    public int Binding;
    public Dictionary<ItemPramenter,string> OtherParams;
    public int Id, GoodsID, Forge_level, Series, GCount, Using;
    public string Creator, Endtime, Starttime, Props;
    public int Site, BagIndex;
}
record ShopItem(int ReputeDBID,int ReputeLevel,int Honor) {
    public int GoodsIndex, GoodsPrice, TongFund;
    public Tab ShopTab = new();
    public class Tab { public int MoneyType; }
}
record ReputeInfo(int DBID,int Level);
class RoleData {
    public List<ReputeInfo> Repute = new();
    public long TotalValue;
    public int RoleID, FactionID,SubID,Level,RoleSex;
    public List<GoodsData> GoodsDataList;
}
class RoleDataMini {
    public int WeaponID, WeaponEnhanceLevel, WeaponSeries;
}
static partial class Global {
    public static class Data {
        public static RoleData RoleData = new();
    }
}

// Synthetic decoded rolls exercise tooltip presentation only. Wire format
// and base64 decoding are covered by the inventory packet tests.
class ItemGenByteData {
    public bool HaveBookProperties {get; set;}
    public List<int> BookPropertyValue {get; set;}
    public int BasicPropCount {get; set;}
    public List<int> BasicPropValue {get; set;}
    public int GreenPropCount {get; set;}
    public List<int> GreenPropValue {get; set;}
    public int HiddenProbsCount {get; set;}
    public List<int> HiddenProbsValue {get; set;}
}
static class DataHelper {
    public static T BytesToObject<T>(byte[] data,int offset,int length) =>
        JsonSerializer.Deserialize<T>(data.AsSpan(offset,length));
}
