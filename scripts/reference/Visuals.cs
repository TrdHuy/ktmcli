using System;
using System.Text.Json;
using System.Xml.Linq;
using System.Linq;
using FSPlay.KiemVu.Loader;
using FSPlay.KiemVu.Entities.Config;

Loader.LoadRoleAvarta(XElement.Load("roleavarta.xml"));
Loader.LoadFaction(XElement.Load("faction.xml"));
Loader.LoadEffects(XElement.Load("stateeffect.xml"));
Loader.LoadElement(XElement.Load("element.xml"));
foreach(var record in new object[]{
    Loader.RoleAvartas,Loader.Factions,Loader.ListEffects,Loader.ElementXML,
    XElement.Load("playerpray.xml").Elements("Pray").Select(PlayerPrayXML.Parse),
    KTSeashellCircle.Parse(XElement.Load("ktseashellcircle.xml")),
    MonsterActionSetXML.Parse(XElement.Load("monsteractionset.xml")),
    XElement.Load("bulletconfig.xml").Elements("Bullet").Select(BulletConfig.Parse),
    BulletActionSetXML.Parse(XElement.Load("bulletactionset.xml"))
}) Console.WriteLine(JsonSerializer.Serialize(record));

namespace FSPlay.KiemVu.Entities.ActionSet {}
namespace FSPlay.KiemVu.Factory.Animation {}
namespace UnityEngine {public class Sprite {}}
