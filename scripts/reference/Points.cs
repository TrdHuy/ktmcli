using System;
using System.Globalization;
using System.Text.Json;
using FSPlay.Drawing;

CultureInfo.CurrentCulture = CultureInfo.InvariantCulture;

static int[] Pair(Point p) => new[]{p.X,p.Y};
static int[] ConvertChecked(Func<PointF,Point> convert, PointF value)
{
    try { return Pair(convert(value)); }
    catch (OverflowException) { return null; }
}

float[] inputs = {-2147483648f,-7800.5f,-20.9f,-3.5f,-2.5f,-1.5f,-0.5f,-0.01f,0,
                  0.5f,1.5f,2.5f,3.5f,19.999f,20,39.9f,7800.5f,2147483520f,2147483648f};
int[] packed = {0,1,-1,65535,65536,0x12345678,int.MinValue,int.MaxValue};
int index = 0;
foreach (var x in inputs)
foreach (var y in inputs)
{
    var position = new PointF(x,y);
    var word = packed[index++ % packed.Length];
    var cell = new Point(word);
    PointF wider = cell;
    var moved = cell;
    moved.Offset(17,-13);
    Console.WriteLine(JsonSerializer.Serialize(new {
        x=(double)x, y=(double)y, word, cell=Pair(cell), moved=Pair(moved),
        equal=cell==moved, empty=cell.IsEmpty, floatEmpty=position.IsEmpty,
        same=wider==position, different=wider!=position, hash=cell.GetHashCode(),
        floatHash=ConvertChecked(Point.Truncate,position)==null ? (int?)null : position.GetHashCode(),
        nearest=ConvertChecked(Point.Round,position),
        upper=ConvertChecked(Point.Ceiling,position),
        truncated=ConvertChecked(Point.Truncate,position)
    }));
}
