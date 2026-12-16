using System;
using System.Globalization;
using System.Text.Json;
using static FSPlay.KiemVu.Entities.Enum;

class Probe {
    static void Main() {
        CultureInfo.CurrentCulture = CultureInfo.InvariantCulture;
        foreach (var rank in new[]{-2,-1,0,1,2,3,4,5,6,99}) {
            KTGlobal.GetMoneyDisplayImage((MoneyType)rank,out _,out _,out string icon);
            Console.WriteLine(JsonSerializer.Serialize(new {
                rank, icon, guild=KTGlobal.GetGuildRankName(rank), family=KTGlobal.GetFamilyRankName(rank)
            }));
        }
        foreach (var value in new long[]{0,1,999,1000,9999,10000,10001,99999,100000,1234567,
                                        99999999,100000000,100000001,100020004,200030000,int.MaxValue}) {
            Console.WriteLine(JsonSerializer.Serialize(new {
                value, money=KTGlobal.GetDisplayMoney(value), grouped=KTGlobal.GetDisplayNumber((long?)value)
            }));
        }
        foreach (int boundary in new[]{0,60,600,3600,7200,86400,90000,172800}) {
            for (int second=boundary-1; second<=boundary+2; second++) {
                Console.WriteLine(JsonSerializer.Serialize(new {
                    second, compact=KTGlobal.DisplayTime(second),
                    online=KTGlobal.DisplayTimeHourMinuteSecondOnly(second)
                }));
            }
        }
    }
}
