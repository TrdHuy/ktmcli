using System;
using System.Text.Json;
using System.Xml.Linq;
using System.IO;
using FSPlay.KiemVu.Loader;
var stdout=Console.Out;
Console.SetOut(TextWriter.Null);
Loader.LoadMapConfig(XElement.Load("mapconfig.xml"));
Loader.LoadWorldMap(XElement.Load("worldmap.xml"));
Loader.LoadColonyMaps(XElement.Load("colonymap.xml"));
Loader.LoadCrossServerMap(XElement.Load("crossservermap.xml"));
Loader.LoadRoleTitles(XElement.Load("title.xml"));
Loader.LoadOfficeTitles(XElement.Load("officetitle.xml"));
Loader.LoadMantleTitles(XElement.Load("mantletitle.xml"));
Loader.LoadReputes(XElement.Load("repute.xml"));
Loader.LoadLifeSkills(XElement.Load("lifeskill.xml"));
Console.SetOut(stdout);
foreach(var record in new object[]{Loader.Maps,Loader.WorldMap,Loader.ColonyMaps,Loader.CrossServerMap,Loader.RoleTitles,Loader.OfficeTitles,Loader.MantleTitles,Loader.Reputes,Loader.LifeSkills,FSPlay.KiemVu.Entities.Config.MapSetting.Parse(XElement.Load("setting.xml"))})
    Console.WriteLine(JsonSerializer.Serialize(record));
