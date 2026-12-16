using System;
using System.Text.Json;

partial class Probe {
    class Slider {
        float current;
        public float value {
            get => current;
            set => current = Math.Clamp(value,0,1);
        }
        public string text = "";
    }

    readonly Slider UISlider_HPBar=new(), UISlider_MPBar=new(), UISlider_VitalityBar=new(), UISlider_ExpBar=new();
    readonly Slider UIText_HPValue=new(), UIText_MPValue=new(), UIText_VitalityValue=new();
    int _HP, _HPMax, _MP, _MPMax, _Vitality, _VitalityMax;
    long _Exp, _ExpMax;

    void Run() {
        foreach (int cap in new[]{0,100,0,999})
            foreach (int n in new[]{0,22,100,1000,-10}) {
                _HP=n; _MP=n+1; _Vitality=n+2; _Exp=n*100000000L;
                _HPMax=_MPMax=_VitalityMax=cap;
                _ExpMax=cap*100000000L;
                UpdateHP(); UpdateMP(); UpdateVitality(); UpdateExp();
                foreach (var extra in new[]{"",":1293250",":-10",":bad",":0"})
                    foreach (int level in new[]{9,10}) {
                        var body = $"7:{level}:{_Exp}:{_ExpMax}{extra}";
                        long reward = GetExperienceAward(body.Split(':'),9,325000000,level,_Exp);
                        Console.WriteLine(JsonSerializer.Serialize(new {
                            n,cap,body,reward,
                            labels=new[]{UIText_HPValue.text,UIText_MPValue.text,UIText_VitalityValue.text},
                            bars=new[]{UISlider_HPBar.value,UISlider_MPBar.value,UISlider_VitalityBar.value,UISlider_ExpBar.value}
                        }));
                    }
            }
    }
    static void Main() => new Probe().Run();
}
