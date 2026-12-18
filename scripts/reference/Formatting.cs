using System;
using System.Globalization;
using System.Text.Json;
using static FSPlay.KiemVu.Entities.Enum;

class Probe {
    static void Main() {
        CultureInfo.CurrentCulture = CultureInfo.InvariantCulture;
        var settings = new System.Collections.Generic.Dictionary<string, object>();
        foreach (var field in typeof(FSPlay.KiemVu.KTGlobal).GetFields()) {
            if (field.IsLiteral) settings[field.Name] = field.GetRawConstantValue();
        }
        Console.WriteLine(JsonSerializer.Serialize(new {
            settings, fee=KTGlobal.GetDisplayMoney(FSPlay.KiemVu.KTGlobal.CreateGuildFee)
        }));
        foreach (var rank in new[]{-2,-1,0,1,2,3,4,5,6,99}) {
            KTGlobal.GetMoneyDisplayImage((MoneyType)rank,out _,out _,out string icon);
            Console.WriteLine(JsonSerializer.Serialize(new {
                rank, icon, currency=KTGlobal.GetMoneyName((MoneyType)rank), sex=KTGlobal.SexToString(rank),
                guild=KTGlobal.GetGuildRankName(rank), family=KTGlobal.GetFamilyRankName(rank)
            }));
        }
        // Unit selection compares the rounded value against one. Include
        // exact half-way values on both sides of an even final digit.
        foreach (int shift in new[]{10,20,30,40}) {
            long unit = 1L << shift;
            foreach (long bytes in new[]{0,1,unit-1,unit,unit+1,unit+unit/200,unit+unit/200+1,
                                        unit*9/8,unit*11/8,2*unit-1,2*unit,2*unit+1,100*unit,1024*unit-1}) {
                Console.WriteLine(JsonSerializer.Serialize(new { bytes, size_label=KTGlobal.BytesToString(bytes) }));
            }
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
