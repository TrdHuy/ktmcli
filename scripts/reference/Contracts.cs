using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Text.Json;
using System.Text.RegularExpressions;
using ProtoBuf;
using System.Xml.Serialization;

// Exercise the actual serializer, constructors and default values in the pinned assembly.
class Contracts
{
    static string Key(Type type) => Regex.Replace(type.Name, @"(?<=[a-z0-9])(?=[A-Z])", "_").ToLowerInvariant();
    static int Tag(MemberInfo member) => member.GetCustomAttribute<ProtoMemberAttribute>()?.Tag ?? 0;
    static IEnumerable<MemberInfo> Fields(Type type) => type.GetMembers()
        .Where(m => Tag(m) > 0).OrderBy(Tag);
    static Type Kind(MemberInfo m) => m is FieldInfo f ? f.FieldType : ((PropertyInfo)m).PropertyType;
    static object Get(MemberInfo m, object obj) => m is FieldInfo f ? f.GetValue(obj) : ((PropertyInfo)m).GetValue(obj);

    static string Format(Type t)
    {
        if (t == typeof(byte[])) return "bytes";
        if (t == typeof(DateTime)) return "date";
        if (t.IsArray) return "*" + Format(t.GetElementType());
        if (t.IsGenericType)
        {
            var args = t.GetGenericArguments();
            if (t.GetGenericTypeDefinition() == typeof(List<>)) return "*" + Format(args[0]);
            if (t.GetGenericTypeDefinition() == typeof(Dictionary<,>) && (args[0] == typeof(int) || args[0].IsEnum))
                return "%" + Format(args[1]);
            throw new NotSupportedException(t.Name);
        }
        if (t.IsEnum) return "int";
        if (t.GetCustomAttribute<ProtoContractAttribute>() != null) return Key(t);
        return Type.GetTypeCode(t) switch {
            TypeCode.UInt32 => "uint", TypeCode.Int32 => "int", TypeCode.Int16 => "short", TypeCode.Int64 => "long",
            TypeCode.Boolean => "bool", TypeCode.String => "text",
            TypeCode.Single => "float", TypeCode.Double => "double",
            _ => throw new NotSupportedException(t.Name)
        };
    }

    static object Create(Type t, int n)
    {
        if (t == typeof(DateTime)) return new DateTime(621355968000000000L+n*10000L);
        if (t == typeof(string)) return n < 0 ? "" : "Thử " + n;
        if (t == typeof(byte[])) return new byte[]{0, 255, 128, 1};
        if (t.IsEnum) return Enum.GetValues(t).GetValue(Math.Abs(n)%Enum.GetValues(t).Length);
        if (t == typeof(bool)) return n > 0;
        if (t == typeof(uint)) return unchecked((uint)n);
        if (t == typeof(long)) return n * 4294967296L;
        if (t == typeof(float) || t == typeof(double)) return Convert.ChangeType(n + 0.125, t);
        if (t.IsPrimitive) return Convert.ChangeType(n, t);
        if (t.IsArray || t.IsGenericType)
        {
            var item = t.IsArray ? t.GetElementType() : t.GetGenericArguments().Last();
            var entries = new[] { Create(item,n), Create(item,n+1) };
            if (t.IsArray) {
                var result = Array.CreateInstance(item,2);
                Array.Copy(entries,result,2);
                return result;
            }
            var collection = Activator.CreateInstance(t);
            if (collection is IDictionary map) {
                var key = t.GetGenericArguments()[0];
                if (key.IsEnum) {
                    var keys = Enum.GetValues(key);
                    map[keys.GetValue(0)]=entries[0];
                    map[keys.GetValue(3)]=entries[1];
                } else {
                    map[0]=entries[0];
                    map[11]=entries[1];
                }
            } else foreach (var entry in entries) ((IList)collection).Add(entry);
            return collection;
        }
        var value = Activator.CreateInstance(t);
        foreach (var field in Fields(t))
        {
            var part = Create(Kind(field),n + Tag(field));
            if (field is FieldInfo f) f.SetValue(value,part);
            else ((PropertyInfo)field).SetValue(value,part);
        }
        return value;
    }

    static object Snapshot(object value)
    {
        if (value is DateTime date) return date.Ticks.ToString();
        if (value == null || value is string || value.GetType().IsValueType) return value;
        if (value is byte[] bytes) return Convert.ToHexString(bytes).ToLowerInvariant();
        if (value is IDictionary map) return map.Keys.Cast<object>().ToDictionary(k=>Convert.ToInt32(k),k=>Snapshot(map[k]));
        if (value is IEnumerable list) return list.Cast<object>().Select(Snapshot).ToArray();
        return Fields(value.GetType()).ToDictionary(Tag,m=>Snapshot(Get(m,value)));
    }

    static void Cases<T>() where T:new()
    {
        var type = typeof(T);
        var name = Key(type);
        var defaults = new T();
        var types = Fields(type).ToDictionary(Tag,m=>Format(Kind(m)));
        foreach (var input in new[]{defaults,(T)Create(type,130),(T)Create(type,-500),(T)Create(type,-1)})
        {
            using var stream = new MemoryStream();
            Serializer.Serialize(stream,input);
            stream.Position = 0;
            var output = Serializer.Deserialize<T>(stream);
            var hex = Convert.ToHexString(stream.ToArray()).ToLowerInvariant();
            var points = type.GetProperties().Where(p=>p.PropertyType==typeof(UnityEngine.Vector2))
                .Select(p=>(UnityEngine.Vector2)p.GetValue(output)).Select(v=>new[]{v.x,v.y});
            object extra = name switch {
                "goods_data" => new object[]{type.GetProperty("Creator").GetValue(output),output.ToString()},
                "skill_data" => new object[]{type.GetProperty("Level").GetValue(output),type.GetProperty("IsCooldown").GetValue(output)},
                "buffer_data" or "client_lua_packet" => new object[]{output.ToString()},
                "repute_info" => new object[]{type.GetProperty("Camp").GetValue(output),type.GetProperty("Class").GetValue(output)},
                "team_info" when type.GetProperty("Members").GetValue(output)!=null => new object[]{type.GetProperty("TotalMembers").GetValue(output)},
                _ => Array.Empty<object>()
            };
            object config = null;
            if (name is "bonus_download" or "rechage_acitivty" or "every_day_on_line_event" or
                "seven_days_login" or "total_day_login_series" or "level_up_gift_config" or "yue_ka_data")
            {
                // .NET 8 reads the computed Items collection before assigning
                // its backing text attribute. Compare persisted fields only.
                var overrides = new XmlAttributeOverrides();
                if (name is "level_up_gift_config" or "total_day_login_series")
                {
                    var entry = Kind(Fields(type).First()).GetGenericArguments()[0];
                    overrides.Add(entry, "Items", new XmlAttributes { XmlIgnore=true });
                }
                var serializer = new XmlSerializer(type,overrides);
                using var xml = new MemoryStream();
                serializer.Serialize(xml,input);
                xml.Position = 0;
                config = new { xml=System.Text.Encoding.UTF8.GetString(xml.ToArray()), fields=Snapshot(serializer.Deserialize(xml)) };
            }
            Console.WriteLine(JsonSerializer.Serialize(new {name,types,hex,fields=Snapshot(output),points,extra,config}));
        }
    }

    public static void Main()
    {
        foreach(var type in Assembly.GetExecutingAssembly().GetTypes().Where(t=>
            t.IsClass && t.GetCustomAttribute<ProtoContractAttribute>()!=null).OrderBy(Key))
            typeof(Contracts).GetMethod(nameof(Cases),BindingFlags.Static|BindingFlags.NonPublic)
                .MakeGenericMethod(type).Invoke(null,null);
    }
}
