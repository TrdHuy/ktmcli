using System;
using System.Linq;
using System.Text.Json;
using Server.Data;
using FSPlay.GameEngine.Logic;
using FSPlay.KiemVu.Loader;

class Activities
{
    static void Main()
    {
        const string rewards = "101,1|102,2|invalid|104,x|105,6,7|106,-3";
        var steps = Enumerable.Range(1,20).ToArray();
        var random = new Random(112);
        for(int i=0;i<160;i++) {
            int level=i%24, seconds=i%45, days=i%9, claimed=i%5, id=i%21;
            Global.Data.RoleData.Level=level;
            int bits=random.Next(), next=random.Next();
            var levels=new LevelUpGiftConfig {
                LevelUpItem=steps.Select(x=>new LevelUpItem{ID=x,ToLevel=x,LevelUpGift=rewards}).ToList(),
                BitFlags=[bits,next]
            };
            var series=new TotalDayLoginSeries {
                Gift=steps.Select(x=>new Gift{ID=x,TimeOl=x,GoodsID=rewards}).ToList(),
                LoginNum=days,Flag=bits
            };
            var online=new EveryDayOnLineEvent {
                Item=steps.Select(x=>new EveryDayOnLine{StepID=x,TimeSecs=x*2}).ToList(),
                DayOnlineSecond=seconds,EveryDayOnLineAwardStep=claimed,
                EveryDayOnLineAwardGoodsID=rewards,ReceiveTick=100250
            };
            var week=new SevenDaysLogin {
                SevenDaysLoginItem=steps.Select(x=>new SevenDaysLoginItem{ID=x*10,Days=x}).ToList(),
                SeriesLoginNum=days,SeriesLoginGetAwardStep=claimed,SeriesLoginAwardGoodsID=rewards
            };
            var month=new YueKaData{CurrDay=5,AwardInfo=i%3==0?"":"1200"};
            int day=i%7+1, before=month.GetStateAtDay(day);
            month.SetStateAtDay(day,1);
            int discount=new[]{0,1,50,75,100}[i%5];
            int money=i%4, price=113;
            Loader.Items.Clear();
            if(i%3!=0) Loader.Items[5]=new(){Price=price};
            var shop=new ShopItem{ShopTab=new ShopTab{MoneyType=money,Discount=discount},ItemID=5,GoodsPrice=71};
            var flags=new[]{"1,0:2","11:1","0,1","0:1",null};
            var hints=new RechageAcitivty{
                _TotalConsume=new(){BtnState=flags[i%5]},_TotalRechage=new(){BtnState=flags[(i+1)%5]},
                _FistRechage=new(){BtnState=flags[(i+2)%5]},_DayRechage=new(){BtnState=flags[(i+3)%5]}
            };
            var values=new object[]{
                levels.HasSomethingToGet,levels.GetState(id),series.HasSomethingToGet,series.GetState(id),
                online.LocalOnlineSec,online.HasThingToGet,online.NextAward,online.CurrentAward,
                online.CurrentAwardInfo?.StepID,week.HasSomethingToGet,week.CurrentAwardInfo?.ID,
                online.GetReceivedAwardItemInfo(days,out int item,out int amount),item,amount,
                week.GetReceivedAwardItemInfo(days,out int received,out int qty),received,qty,
                before,month.AwardInfo,shop.OldPrice,shop.Price,shop.IsDiscount,
                hints.HasTotalConsumeHint,hints.HasTotalRechargeHint,hints.HasFirstRechargeHint,hints.HasEverydayRechargeHint,
                series.Gift[0].Items.Select(p=>new[]{p.Key,p.Value}),
                levels.LevelUpItem[0].Items.Select(p=>new[]{p.Key,p.Value})
            };
            Console.WriteLine(JsonSerializer.Serialize(new {level,seconds,days,claimed,id,bits,next,day,discount,money,values}));
        }
    }
}
