// Test doubles at the canvas, decoded packet and skill-body boundaries.
// The item methods, including all choices of level, slot and button, are
// compiled from the same revision as the item loader.
using System;
using System.Linq;
using System.Collections.Generic;
using System.Text.Json;
using FSPlay.KiemVu;
using FSPlay.KiemVu.Entities.Config;
using FSPlay.KiemVu.Loader;
using static FSPlay.KiemVu.Entities.Enum;

record AddGoodsData(int RoleID,int ID,int GoodsID,int Using,int ForgeLevel,string NewEndTime,
    int Site,string Props,int GoodsNum,int Binding,int Strong,int BagIndex,int Series,
    Dictionary<ItemPramenter,string> OtherParams);

class UISuperToolTip_Component {
    public string Title, ShortDesc, IconBundleDir, IconAtlasName, IconSpriteName, Content, AuthorName, PriceText;
    public Color TitleColor;
    public float TotalStar;
    public bool ShowItemBoxBackground, IconPixelPerfect, ShowFunctionButtons, ShowBottomDesc, Built;
    public UISuperToolTip.SuperToolTipEquipStarColor EquipStarColor;
    public List<KeyValuePair<string,Action>> Buttons;
    public Action Close;
    public void Build() => Built=true;
}

class UISuperToolTip {
    public enum SuperToolTipEquipStarColor { Basic, Blue, Purple, Orange, Yellow }
    public bool ShowSubToolTip, Built;
    public UISuperToolTip_Component MainToolTip = new(), SubToolTip = new();
    public void Build() => Built=true;
}

class PlayZone {
    public static PlayZone GlobalPlayZone = new();
    public UISuperToolTip UISuperToolTip;
    public void OpenUISuperToolTip() => UISuperToolTip = new();
    public void CloseUISuperToolTip() {
        UISuperToolTip?.MainToolTip.Close?.Invoke();
        UISuperToolTip?.SubToolTip.Close?.Invoke();
        UISuperToolTip=null;
    }
}

record SkillDataEx(string Name, string FullDesc, int Scale) {
    public Dictionary<int,int> Properties => new() {{1,Scale},{5,5*Scale},{10,10*Scale}};
}
namespace FSPlay.KiemVu.Loader {
    public static partial class Loader {
        internal static Dictionary<int, SkillDataEx> Skills = new() {
            [7]=new("A","Test",1),[8]=new("B","Other",10)
        };
    }
}
namespace FSPlay.KiemVu {
    static partial class KTGlobal {
        static string AnalysisPropertyInfo(SkillDataEx skill, int amount, int level) {
            if (amount != skill.Scale*level) throw new InvalidOperationException();
            return "Aura: +"+amount;
        }
    }
}

static class PanelCases {
    static void Require(bool ok) {
        if (!ok) throw new InvalidOperationException("Unexpected panel lifecycle");
    }
    static object Additions() {
        var role=new RoleData{RoleID=7};
        var valid=new AddGoodsData(7,40,100,-1,2,"2026-03-01 22$24$59",0,"part",3,1,70,2,5,new());
        Require(KTGlobal.ApplyBagItemNotification(null,valid)==null);
        Require(KTGlobal.ApplyBagItemNotification(role,null)==null);
        foreach (var invalid in new[]{valid with {RoleID=8},valid with {ID=-1},valid with {Site=1}})
            Require(KTGlobal.ApplyBagItemNotification(role,invalid)==null);
        Require(role.GoodsDataList==null);
        var row=KTGlobal.ApplyBagItemNotification(role,valid);
        Require(KTGlobal.ApplyBagItemNotification(role,valid)==null && role.GoodsDataList.Count==1);
        return new object[]{row.Id,row.GoodsID,row.Using,row.Forge_level,row.Starttime,row.Endtime,row.Site,
            row.Props,row.GCount,row.Binding,row.BagIndex,row.Strong,row.Series,row.OtherParams};
    }
    static IEnumerable<object> Skills() {
        var item = new ItemData { FightPower=2,BookProperty=new BookAttr {
            StrInitMin=640, StrInitMax=930, DexInitMin=210, DexInitMax=810,
            VitInitMin=310, VitInitMax=910, EngInitMin=410, EngInitMax=920
        }};
        foreach (byte tier in new byte[]{1,2})
        foreach (int level in new[]{0,1,3,10})
        foreach (bool learned in new[]{false,true}) {
            item.Level=tier;
            item.BookProperty.SkillID1=(short)(learned?7:0);
            item.BookProperty.SkillID4=(short)(learned?8:0);
            var rolls=new ItemGenByteData{HaveBookProperties=true,BookPropertyValue=new(){1,-1,3,0}};
            var row=new GoodsData {
                Props=level>0 ? Convert.ToBase64String(JsonSerializer.SerializeToUtf8Bytes(rolls)) : "",
                OtherParams=new(){{ItemPramenter.Pram_1,level.ToString()},{ItemPramenter.Pram_2,"18"},{ItemPramenter.Pram_3,"241"}}
            };
            yield return new {tier,level,learned,body=KTGlobal.InitBookProperty(row,item,0,0)};
        }
        foreach (int nearby in new[]{0,8})
        foreach (int world in new[]{0,7}) {
            item.NearbyZhenSkill=nearby;
            item.ZhenSkillID=world;
            yield return new {nearby,world,body=KTGlobal.InitZhenProperty(new GoodsData(),item)};
        }
    }
    static IEnumerable<object> Tips() {
        var role=Global.Data.RoleData;
        var saved=role.GoodsDataList;
        var canvas=PlayZone.GlobalPlayZone;
        KTGlobal.ShowItemInfo(null);
        KTGlobal.ShowItemInfo(new GoodsData{GoodsID=-1});
        Require(canvas.UISuperToolTip==null);
        var gear=Loader.Items.Values.First(x=>x.IsEquip && x.DetailType==3 && x.ListReqProp!=null && x.Series>=1);
        var plain=Loader.Items.Values.First(x=>!x.IsEquip);
        int slot=(int)KTGlobal.GetEquipPositionByEquipType(KTGlobal.GetEquipType(gear.DetailType));
        foreach(var item in new[]{gear,plain})
        foreach(var loc in new[]{-1,slot,slot+100})
        foreach(var offer in new[]{-1,0,1,2,3,4,5})
        foreach(bool equipped in new[]{false,true}) {
            var row=KTGlobal.CreateItemPreview(item);
            row.Id=44;row.Using=loc;row.Binding=equipped?1:0;
            var old=KTGlobal.CreateItemPreview(gear);old.Id=43;old.Using=slot;
            role.GoodsDataList=new();
            if (equipped) role.GoodsDataList.Add(loc==slot ? row : old);
            var shop=offer<0?null:new ShopItem(0,0,0) {
                GoodsPrice=20001,TongFund=offer==4?17:0,GoodsIndex=offer==5?plain.ItemID:0,
                ShopTab=new(){MoneyType=offer}
            };
            var controls=equipped?new List<KeyValuePair<string,Action>>{new("preview",()=>{})}:null;
            KTGlobal.ShowItemInfo(row,controls,shop);
            var panel=canvas.UISuperToolTip;
            var card=panel.MainToolTip;
            Require(card.Built && panel.Built && card.ShowItemBoxBackground && card.IconPixelPerfect && card.ShowBottomDesc);
            Require(panel.ShowSubToolTip==panel.SubToolTip.Built && !panel.SubToolTip.ShowFunctionButtons);
            yield return new {item.ItemID,loc,slot,old=gear.ItemID,token=plain.ItemID,offer,equipped,
                card.Title,card.PriceText,card.AuthorName,card.IconBundleDir,card.IconSpriteName,card.Content,
                card.ShowFunctionButtons,panel.ShowSubToolTip};
            KTGlobal.CloseItemInfo();
            Require(canvas.UISuperToolTip==null && card.Buttons==null && !card.ShowFunctionButtons);
            Require(card.Title=="" && card.Content=="" && !card.ShowItemBoxBackground && !card.ShowBottomDesc);
        }
        role.GoodsDataList=saved;
    }

    static int Mounts() {
        // The old helper has no live caller. Its output is the unrolled
        // branch of the current helper, so it needs no separate runtime UI.
        var mounts=Loader.Items.Values.Where(x=>x.IsEquip && x.DetailType==12).ToArray();
        Require(KTGlobal.InitHorsePropertyOld(null)=="");
        foreach (var item in mounts)
            Require(KTGlobal.InitHorsePropertyOld(item)==KTGlobal.InitHorseProperty(item,"",0));
        return mounts.Length;
    }

    public static object Run()=>new {
        mounts=Mounts(),
        added=Additions(), skills=Skills(), tips=Tips(),
        hp=KTGlobal.ListHPMedicines.Keys, mp=KTGlobal.ListMPMedicines.Keys,
        food=KTGlobal.ListFoods.Keys, wine=KTGlobal.ListWines.Keys, crystals=KTGlobal.ListCrystalStones.Keys
    };
}
