"""Exercise a different map using synthetic login replies on a disposable Android emulator."""

import argparse
import base64
import hashlib
import json
import os
import struct
import subprocess
import sys
import tempfile
import threading
import time
from contextlib import ExitStack
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from socketserver import StreamRequestHandler, ThreadingTCPServer

DEVICE = os.environ.get("ANDROID_SERIAL","")
PKG = "synclab.wayfarer"
HOST = "127.0.0.1"


def adb(*args):
    return subprocess.check_output(["adb", "-s", DEVICE, *args], timeout=25)


# Tâm các nút của bảng Nhân Vật dựng từ prefab, cùng cỡ 1920x1080. Gói nội dung phải có panels.json.
ROLE_TAPS = {
    "info": (1687,315), "standing": (1687,465), "titles": (1687,615), "details": (1687,765),
    "reserve": (514,435), "change": (689,435), "face": (369,207), "close": (1599,118),
    "points": (1076,779), "second-title": (1271,342), "set-title": (1465,938),
}
# Bottom-bar cell centers at the fixture's 1920x1080 resolution with no safe inset.
BOTTOM_TAPS = {
    "toggle": (1856, 563),
    "nearby": (430, 1033),
    "profile": (1754, 559),
    "bag": (1754, 658),
    "skills": (1859, 658),
    "crafting": (1754, 752),
    "guild": (1859, 752),
    "family": (1754, 846),
    "friends": (1859, 846),
    "book": (1754, 937),
    "people": (1859, 937),
    "mail": (1754, 1030),
    "settings": (1859, 1030),
}


def bottom_tap(name):
    x, y = BOTTOM_TAPS[name]
    adb("shell", "input", "tap", str(x), str(y))
    if name == "toggle":
        # Allow the 200 ms slide to finish before tapping a launcher.
        time.sleep(0.4)


def number(value):
    value &= (1 << 64) - 1
    data = bytearray()
    while value >= 128:
        data.append(128 | (value & 127))
        value >>= 7
    data.append(value)
    return bytes(data)


def record(fields):
    data = b""
    for tag, value in fields.items():
        if isinstance(value, int):
            data += number(tag * 8) + number(value)
        else:
            raw = value if isinstance(value,bytes) else value.encode()
            data += number(tag * 8 + 2) + number(len(raw)) + raw
    return data


class Account(BaseHTTPRequestHandler):
    def do_POST(self):
        answer = {
            "/LoginSDK.aspx": {3: "sample"},
            "/VerifyAccount.aspx": {1: "7", 2: "test", 3: 1, 4: "0", 5: "fixture"},
        }
        body = self.rfile.read(int(self.headers["Content-Length"]))
        if self.path=="/WriteUserLogInServerId.aspx":
            visit=decode(body,raw=True)
            assert self.headers["Content-Type"]=="application/x-www-form-urlencoded"
            assert visit[3]==7 and visit[4]==b"7"
            assert visit[2]==hashlib.md5(str(visit[1]).encode()).hexdigest().upper().encode()
            data=b""
        elif self.path=="/GetServerList.aspx":
            assert body==b"strUID=-1"
            item = record({2:7,5:"Sample A",7:4,13:"Test"})
            busy = record({2:8,5:"Sample B",7:1})
            data = record({1:item,2:item,3:record({2:7})})+record({1:busy,2:busy})
        else:
            data = record(answer[self.path])
        self.send_response(200)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass


class Game(StreamRequestHandler):
    def send_school(self):
        assert self.server.school.wait(15)
        change=record({1:9,2:5,3:2})
        self.wfile.write(struct.pack("<IH",len(change)+2,50003)+change)
        learned=record({1:4,2:record({1:123,2:25,3:1})})+record({2:record({1:124,2:107,3:1,7:1})})
        self.wfile.write(struct.pack("<IH",len(learned)+2,45000)+learned)

    def handle(self):
        self.connection.settimeout(150)
        initialized = False
        replies = {
            20: b"7:test:fixture:0",
            100: b"1",
            101: b"1:9$0$1$Sample$12$0$",
            104: record(
                {
                    1: 9,
                    2: "Sample",
                    3: 1,
                    24: 1000,
                    25: 36,
                    61: record({2:100}),
                    30: "-1|101|1401|-1|-1|-1|-1|-1|-1|-1",
                    27: record({1: 1, 2: 3737, 3: 3, 9: 1}),
                    5: 12,
                    12: 1,
                    13: 5700,
                    14: 3260,
                    16: 45,
                    17: 100,
                    18: 60,
                    19: 90,
                    20: 4,
                    21: 80,
                    50: 10,
                }
            ) + (b"" if self.server.materials_only else record({27: record({1: 2, 2: 100, 3: -1, 9: 3, 11: 2})})),
            105: b"9:0",
            106: b"9",
        }
        if self.server.materials_only:
            # Match the post-reconnect bag. A potion is added by the startup events.
            for db,kind,slot in [(37,106,5),(91,183,10),(92,183,11)]:
                replies[104]+=record({27:record({1:db,2:kind,3:-1,9:1,11:slot})})
            replies[104]+=record({41:500,7:500})
        if self.server.shop_only:
            replies[104]+=record({27:record({1:37,2:106,3:-1,9:1,11:5}),41:500})
        if self.server.creation:
            replies[101] = b"1:8$0$1$Sample$12$0$"
            replies[40000] = b"1:6"
            replies[102] = b"2:8$0$1$Sample$12$0$|9$1$0$Newhero$1$0$"
        returning = self.server.disconnect.is_set()
        if returning:
            manual = record({1:record({1:1,4:1,15:0}),2:record({2:800}),3:record({1:1}),4:record({1:1})})
            replies[104] = record({28:record({1:9,2:1,3:1}),52:base64.b64encode(manual).decode(),27:record({1:37,2:106,3:-1,9:1,11:5}),1:9,2:"Sample",3:0,5:12,12:55,13:3000,14:2280,16:45,17:100,50:10})
            replies[104]+=record({25:36,32:120,41:500,27:record({1:91,2:183,3:-1,9:1,11:10})})
            replies[104]+=record({27:record({1:92,2:183,3:-1,9:1,11:11})})
            replies[104]+=record({59:record({1:101,2:1,3:45})})
            for slot,code in [(0,3419),(1,3172),(10,3459)]:
                replies[104]+=record({27:record({1:50+slot,2:code,3:slot,9:1})})
        visits = 0
        attacks = 0
        while header := self.rfile.read(4):
            (size,) = struct.unpack("<I", bytes(v ^ 0x8C for v in header))
            assert 7 <= size <= 4096
            packet = self.rfile.read(size)
            (cmd,) = struct.unpack("<H", bytes(v ^ 0x8C for v in packet[:2]))
            if cmd == 211:
                owner, actor = map(int, bytes(v ^ 0x8C for v in packet[7:]).split(b":"))
                assert owner == 9
                if actor == 490 and returning:
                    # This target's movement is already driven by the scripted 107/413 sequence.
                    continue
                x, y = {37:(5470,3190), 490:(5810,3260), 75:(3040,2280),
                        93:(3040,2280), 65:(3240,2240)}[actor]
                payload = record({1:actor, 2:x, 3:y, 5:1})
                self.wfile.write(struct.pack("<IH", len(payload)+2, cmd)+payload)
                continue
            if cmd == 675:
                fields = bytes(v ^ 0x8C for v in packet[7:]).split(b":")
                assert initialized and len(fields)==4 and fields[:2]==[b"9",b"-1"]
                assert fields[2].isdigit() and fields[3].isdigit()
                continue
            if cmd == 104:
                initialized = True
            if cmd == 23 and not initialized:
                data = decode(bytes(v ^ 0x8C for v in packet[7:]))
                assert data[1] in (-1, 0xffffffff, 0xffffffffffffffff) and data[4] > 0
                payload = record({2: data[2], 3: 1000000, 4: data[4]})
                self.wfile.write(struct.pack("<IH", len(payload) + 2, 23) + payload)
                continue
            if self.server.welfare_only and cmd in (637,541,543,553,634,850):
                self.server.welfare_opens.append(cmd)
            if self.server.creation and cmd in (40000,102,104):
                body = bytes(v ^ 0x8C for v in packet[7:]).decode()
                if cmd == 40000:
                    assert body == "7:test"
                elif cmd == 102:
                    fields = body.split(":")
                    assert fields == ["7","test","1","0","Newhero$","7","1"]
                else:
                    head, model = body.rsplit(":", 1)
                    assert re.fullmatch(r"7:9:[0-9a-f]{32}", head) and model == self.server.device_model, body
                    self.server.created.set()
                    return
                data = replies[cmd]
                self.wfile.write(struct.pack("<IH", len(data)+2,cmd)+data)
                continue
            if cmd in (111,50065,50066,50076) or (cmd==50099 and self.server.people_only):
                body=bytes(v ^ 0x8C for v in packet[7:])
                if cmd==111:
                    assert body==b"75",body
                    gear=record({1:301,2:3737,3:3,4:12,9:1,13:1})
                    message=record({1:75,2:"Leader",4:1,5:18,27:gear})
                    self.wfile.write(struct.pack("<IH",len(message)+2,111)+message)
                    self.server.equipment.set()
                    continue
                elif cmd==50076:
                    assert body in (b"9:0:1",b"9:0:2")
                    page=int(body[-1:])
                    entry=record({2:75,3:"Leader",6:18,7:550,8:1 if page==1 else 11})
                    message=record({1:entry,2:0,3:11})+record({1:record({8:-1000})})
                    self.wfile.write(struct.pack("<IH",len(message)+2,50076)+message)
                    self.server.rank_pages[page-1].set()
                    if page==2 and not self.server.people_only:
                        assert self.server.spawn.wait(30)
                        message=record({1:490,2:"Target",6:2790,7:2250,8:0,9:100,10:100,11:9,12:1,13:3})
                        self.wfile.write(struct.pack("<IH",len(message)+2,122)+message)
                        assert self.server.run_unit.wait(30)
                        message=record({1:490,2:2790,3:2250,4:3240,5:2250,6:"2790_2250|3240_2250",7:3})
                        self.wfile.write(struct.pack("<IH",len(message)+2,107)+message)
                        assert self.server.stop_unit.wait(30)
                        message=record({1:490,2:3240,3:2250,5:3,6:6})
                        self.wfile.write(struct.pack("<IH",len(message)+2,413)+message)
                        for kind in range(2):
                            assert self.server.strike[kind].wait(30)
                            message=record({1:490,2:2,3:2,4:3200,5:2250,6:kind})
                            self.wfile.write(struct.pack("<IH",len(message)+2,45010)+message)
                        assert self.server.fall.wait(30)
                        message=record({1:9,2:490,3:5,4:100,5:0})
                        self.wfile.write(struct.pack("<IH",len(message)+2,45014)+message)
                        assert self.server.return_unit.wait(30)
                        message=record({1:490,2:2790,3:2250,4:0,6:100})
                        self.wfile.write(struct.pack("<IH",len(message)+2,119)+message)
                    continue
                elif cmd==50066:
                    assert body==b"75",body
                    message=record({2:75,3:"Leader",7:18,8:285,9:163,24:1,36:"Sample"})
                    self.wfile.write(struct.pack("<IH",len(message)+2,50066)+message)
                    self.server.located.set()
                    continue
                elif cmd==50065:
                    assert body==b"Leader"
                    if self.server.people_only:
                        peer=record({2:75,3:"Leader",7:18,8:3040,9:2280,11:80,12:80,14:10,22:4,24:55})
                        self.wfile.write(struct.pack("<IH",len(peer)+2,110)+peer)
                    message=record({1:record({2:75,3:"Leader",7:18,22:4,36:"Sample"})})
                    self.wfile.write(struct.pack("<IH",len(message)+2,50065)+message)
                    self.server.found_player.set()
                    continue
                elif cmd==50099:
                    assert body==b"75",body
                    message=record({2:75,3:"Leader",7:18,22:4,36:"Sample"})
                    self.wfile.write(struct.pack("<IH",len(message)+2,50099)+message)
                    self.server.detail.set()
                    continue
            if cmd==160:
                used=decode(bytes(v ^ 0x8C for v in packet[7:]))
                assert used=={1:9,2:37},used
                self.server.consumed.set()
                buff=record({1:9,2:100020,4:1000000,5:500000,6:1,7:1})
                self.wfile.write(struct.pack("<IH",len(buff)+2,45015)+buff)
                continue
            if cmd==150:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"9:31:106"
                assert not self.server.taken.is_set()
                self.wfile.write(struct.pack("<IH",6,148)+b"31:9")
                self.server.taken.set()
                continue
            if cmd==50014:
                values=bytes(v ^ 0x8C for v in packet[7:]).decode().split("|")
                assert values[:3]==["100","100","300"] and values[3]=="1" and values[14]=="1",values
                assert len(values)==15 and not self.server.display_saved.is_set()
                self.server.display_saved.set()
                assert self.server.show_area.wait(20)
                for code, payload in [
                    (50050,record({1:34,2:3100,3:2260,4:20022,5:"Camp"})),
                    (50073,record({2:65,3:"Guest",8:3240,9:2240,11:90,14:10,15:3172,16:3737,18:3419,20:1}))]:
                    self.wfile.write(struct.pack("<IH",len(payload)+2,code)+payload)
                assert self.server.hide_area.wait(20)
                for code, payload in [(50051,b"34:55"),(50074,b"65:55")]:
                    self.wfile.write(struct.pack("<IH",len(payload)+2,code)+payload)
                assert self.server.show_drop.wait(10)
                payload=record({1:9,2:31,3:3045,4:2280,5:106,8:"#00ff00",9:1})
                self.wfile.write(struct.pack("<IH",len(payload)+2,147)+payload)
                continue
            if cmd==50015:
                payload=bytes(v ^ 0x8C for v in packet[7:])
                assert base64.b64decode(payload,validate=True)
                if returning:
                    config=decode(base64.b64decode(payload,validate=True),raw=True)
                    if not self.server.quick_cleared.is_set():
                        # The initial load references a missing item in the quick bar.
                        slots=decode(config[4])
                        assert slots[1]==2**64-1 and slots[2]==2**64-1
                        self.server.quick_cleared.set()
                        continue
                    assert decode(config[2])[1]==1 and decode(config[2])[2]==800
                    assert decode(config[1],raw=True,first=True)[11]==1
                    assert not self.server.auto_saved.is_set()
                    if self.server.auto_payload is None:
                        self.server.auto_payload = payload
                    else:
                        assert self.server.auto_payload == payload
                        self.server.auto_saved.set()
                else:
                    self.server.saved.set()
                continue
            if cmd==50072:
                query=bytes(v ^ 0x8C for v in packet[7:])
                i=self.server.shell_count
                assert query==[b"0:-1",b"1:2",b"2:-1"][i]
                body=[b"0:1:42:-1:21:0:1:0:0:1",b"1:1:21:250:1:0:0:1:1:0:120:1",b"2:1:1:0:0:1:1:0:300"][i]
                self.server.shell_count+=1
                self.wfile.write(struct.pack("<IH",len(body)+2,50072)+body)
                self.server.shell_steps[i].set()
                continue
            if cmd==50095:
                action=int(bytes(v ^ 0x8C for v in packet[7:]))
                assert self.server.steps==action
                self.server.steps+=1
                body=[b"1:106_2:8:1",b"2"][action]
                self.wfile.write(struct.pack("<IH",len(body)+2,50095)+body)
                self.server.stages[action].set()
                continue
            if cmd==50154:
                body=bytes(v ^ 0x8C for v in packet[7:])
                if body==b"1:1":
                    payload=record({2:5,3:1})+record({3:2})
                    self.server.drawing.set()
                else:
                    assert body==b"2" and self.server.drawing.is_set()
                    payload=record({2:5,3:2})
                    self.server.rewarded.set()
                self.wfile.write(struct.pack("<IH",len(payload)+2,50154)+payload)
                if body==b"2":
                    assert self.server.show_rounds.wait(10)
                    values=b"0:106_2|106_3"
                    self.wfile.write(struct.pack("<IH",len(values)+2,50095)+values)
                continue
            if cmd==50135:
                action=int(bytes(v ^ 0x8C for v in packet[7:]))
                assert action==self.server.prays
                self.server.prays+=1
                payload=[b"0:1:0:1:2",b"1:1:2:1_2_0_0_0:1:0:1",b"2:1"][action]
                self.wfile.write(struct.pack("<IH",len(payload)+2,cmd)+payload)
                self.server.blessing[action].set()
                if action==2:
                    assert self.server.show_draw.wait(12)
                    rows=b"".join(record({1:record({1:106,2:i+1})}) for i in range(28))
                    payload=rows+record({2:-1,3:0})
                    self.wfile.write(struct.pack("<IH",len(payload)+2,50154)+payload)
                continue
            if cmd==129:
                body=bytes(v ^ 0x8C for v in packet[7:])
                assert body==b"9:37",body
                item=record({1:37,2:106,3:-1,9:1,11:5})
                sold=record({1:9,2:item,3:501})
                self.wfile.write(struct.pack("<IH",len(sold)+2,129)+sold)
                self.server.sold.set()
                continue
            if cmd==50200:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"2024:test"
                reply=b"-1:demo"
                self.wfile.write(struct.pack("<IH",len(reply)+2,cmd)+reply)
                self.server.contacts[cmd].set()
                assert self.server.open_shop.wait(20)
                offer=record({1:33,2:3141,13:-1})
                tab=record({1:"Store",2:25,3:offer,7:"2099-01-01 00:00:00"})
                self.wfile.write(struct.pack("<IH",len(tab)+2,50032)+tab)
                continue
            if cmd==128:
                body=bytes(v ^ 0x8C for v in packet[7:])
                if body==b"9:33:1:25:-1":
                    self.server.contacts[128].set()
                    continue
                if self.server.sold.is_set():
                    assert body==b"9:37:1:9999:-1"
                    self.wfile.write(struct.pack("<IH",8,128)+b"1:0:37")
                    self.server.recovered.set()
                    continue
                assert body==b"9:33:2:25:-1"
                self.wfile.write(struct.pack("<IH",7,128)+b"1:0:0")
                self.server.bought.set()
                continue
            if cmd in (365,366,367,368):
                query=bytes(v ^ 0x8C for v in packet[7:])
                assert query==(b"9" if cmd==365 else b"9:7")
                letter=record({1:7,3:"Guest",4:"2024-01-15 12:30:00",10:1,11:"Test",13:2,14:3})
                payload={365:record({1:letter}),366:record({1:7,12:"Hello",15:record({2:106,9:2})}),
                         367:b"1:9:7",368:b"9:7:1"}[cmd]
                self.wfile.write(struct.pack("<IH",len(payload)+2,cmd)+payload)
                self.server.contacts[cmd].set()
                if cmd==368 and not self.server.mail_only:
                    assert self.server.directory.wait(10)
                    window=record({1:"UIFamilyList"})
                    self.wfile.write(struct.pack("<IH",len(window)+2,50044)+window)
                continue
            if cmd==50085:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"9"
                listing=record({1:record({1:33,2:"Lotus",3:"Leader",4:200,5:"Welcome",7:29})})
                self.wfile.write(struct.pack("<IH",len(listing)+2,50085)+listing)
                self.server.contacts[50085].set()
                continue
            if cmd==50083:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"9:33"
                self.server.contacts[50083].set()
                assignment=b"9:0:0:33:1:0"
                self.wfile.write(struct.pack("<IH",len(assignment)+2,50122)+assignment)
                continue
            if cmd==50092:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"33"
                family=record({1:33,2:"Lotus",4:200,5:"Welcome",7:record({1:9,2:"Sample",4:1,5:12,7:1}),9:record({2:23,3:"Guest",6:15,7:500,8:record({1:2*1735689600,2:3})}),10:500,11:1})
                self.wfile.write(struct.pack("<IH",len(family)+2,50092)+family)
                self.server.contacts[50092].set()
                continue
            if cmd==50090:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"23:1:33"
                reply=b"200:23:Guest:2:0:15:500:1"
                self.wfile.write(struct.pack("<IH",len(reply)+2,50090)+reply)
                self.server.contacts[50090].set()
                assignment=b"9:24:1:33:1:0"
                self.wfile.write(struct.pack("<IH",len(assignment)+2,50122)+assignment)
                continue
            if cmd==50101:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"9:24"
                summary=record({1:24,2:"River",3:1,4:29,5:2,6:100,7:30000,8:15,9:53,10:200,11:"Welcome",12:"Sample"})
                self.wfile.write(struct.pack("<IH",len(summary)+2,50101)+summary)
                self.server.contacts[50101].set()
                if self.server.contacts[50109].is_set() and not self.server.recruit.is_set():
                    assert self.server.recruit.wait(10)
                    request=b"12:Guest:55:Cloud"
                    self.wfile.write(struct.pack("<IH",len(request)+2,50116)+request)
                continue
            if cmd==50102:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"9:24:1"
                listing=record({1:record({1:33,2:"Lotus",3:29,4:200}),2:record({1:23,2:"Guest",5:15,9:"Lotus",11:1}),3:1,4:1})
                self.wfile.write(struct.pack("<IH",len(listing)+2,50102)+listing)
                self.server.contacts[50102].set()
                continue
            if cmd==50105:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"9:24:1"
                page=record({1:7,2:"Mon",3:"Sun",5:record({1:23,2:"Guest",5:15,9:"Lotus",13:4,14:2}),6:1,7:1})
                self.wfile.write(struct.pack("<IH",len(page)+2,50105)+page)
                self.server.contacts[50105].set()
                continue
            if cmd==50109:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"24"
                land=record({1:1,2:record({2:6,3:"North",5:3,6:4})})
                self.wfile.write(struct.pack("<IH",len(land)+2,50109)+land)
                self.server.contacts[50109].set()
                continue
            if cmd==50117:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"1:12:55:24"
                self.server.contacts[50117].set()
                continue
            if self.server.welfare_only and cmd in (553,554,543,544):
                body=bytes(v ^ 0x8C for v in packet[7:])
                assert body==(b"9:15" if cmd==554 else b"9")
                if cmd==553:
                    page=record({1:record({1:15,2:2,3:"106,1"}),3:1,4:3})
                elif cmd==544:
                    page=b"9:1:1:2:106,1"
                elif cmd==543:
                    page=record({1:record({1:record({1:106,2:1}),2:14,3:1}),3:1,4:2})
                else:
                    page=b"9:15:1"
                self.wfile.write(struct.pack("<IH",len(page)+2,cmd)+page)
                self.server.contacts[cmd].set()
                continue
            if cmd in (634,635):
                assert bytes(v ^ 0x8C for v in packet[7:])==(b"9" if cmd==634 else b"9:15")
                page=record({1:record({1:15,2:2,3:"106,1"})}) if cmd==634 else b"1:15"
                self.wfile.write(struct.pack("<IH",len(page)+2,cmd)+page)
                self.server.contacts[cmd].set()
                continue
            if cmd in (541,542):
                assert bytes(v ^ 0x8C for v in packet[7:])==b"9"
                step=record({1:1,2:300,3:record({1:106,2:1})})+record({3:record({1:106,2:2})})
                page=record({2:1,3:step,4:301}) if cmd==541 else b"9:1:1:301:106,2"
                self.wfile.write(struct.pack("<IH",len(page)+2,cmd)+page)
                self.server.contacts[cmd].set()
                continue
            if cmd in (637,638):
                assert bytes(v ^ 0x8C for v in packet[7:])==(b"9" if cmd==637 else b"9:1:-1")
                first=record({1:record({1:106,2:2}),4:"1:0"})
                page=record({3:first}) if cmd==637 else b"1:1:2"
                self.wfile.write(struct.pack("<IH",len(page)+2,cmd)+page)
                self.server.contacts[cmd].set()
                continue
            if cmd in (850,851):
                assert bytes(v ^ 0x8C for v in packet[7:])==(b"9" if cmd==850 else b"9:1")
                config=record({1:record({1:1,2:"37,2"})})
                page=record({1:1,2:1,3:"0",4:29,5:config}) if cmd==850 else b"9:0"
                self.wfile.write(struct.pack("<IH",len(page)+2,cmd)+page)
                self.server.contacts[cmd].set()
                if cmd==850 or self.server.welfare_only:
                    continue
                self.send_school()
                continue
            if cmd==45001:
                visitor=record({2:93,3:"Visitor",8:3040,9:2280,11:80,12:80,14:10,24:55,32:"Market"})
                self.wfile.write(struct.pack("<IH",len(visitor)+2,110)+visitor)
                payload=decode(bytes(v ^ 0x8C for v in packet[7:]),raw=True)
                assert payload[1]==2 and decode(payload[2])=={1:107,2:1}
                learned=record({1:3,2:record({1:123,2:25,3:1})})+record({2:record({1:124,2:107,3:2,7:1})})
                self.wfile.write(struct.pack("<IH",len(learned)+2,45000)+learned)
                self.server.contacts[cmd].set()
                continue
            if cmd in (45002,45003):
                body=bytes(v ^ 0x8C for v in packet[7:])
                if cmd==45003 and body in (b"25_0",b"25_1"):
                    self.server.contacts[body].set()
                    continue
                assert body==(b"-1|-1|-1|-1|-1|-1|-1|-1|-1|-1" if cmd==45002 else b"1_0")
                self.server.contacts[cmd].set()
                continue
            if cmd==50020:
                assert size==7
                if self.server.joined.is_set() and not self.server.departed.is_set():
                    members=[{2:75,3:"Leader",7:18,11:40,12:100},{2:9,3:"Sample",7:12,11:90,12:100}]
                    message=record({1:4,2:75})+b"".join(record({3:record(person)}) for person in members)
                else:
                    message=record({1:-1,2:-1})
                self.wfile.write(struct.pack("<IH",len(message)+2,50020)+message)
                if not self.server.joined.is_set() or self.server.departed.is_set() or self.server.people_only:
                    continue
                assert self.server.ask_team.wait(18)
                lead = b"9:4"
                applicant = record({2:25,3:"Peer",5:3,7:81,25:1})
                self.wfile.write(struct.pack("<IH",len(lead)+2,50022)+lead)
                self.wfile.write(struct.pack("<IH",len(applicant)+2,50027)+applicant)
                continue
            if cmd==50043:
                assert size==7
                offer=record({1:33,2:3141,12:11,13:1,14:5})
                tab=record({1:"Store",2:25,3:offer,4:2})
                page=record({1:tab,3:record({1:"test",2:"Sample",6:50})})
                self.wfile.write(struct.pack("<IH",len(page)+2,cmd)+page)
                self.server.contacts[cmd].set()
                continue
            if cmd in (142,143,144,145):
                query=bytes(v ^ 0x8C for v in packet[7:])
                assert query=={142:b"9",143:b"-1:22:Alpha:0",144:b"6:9",145:b"23"}[cmd]
                if cmd==142 and self.server.people_only:
                    messages=[(142,record({1:record({1:6,2:75,3:"Leader",4:18,6:1})})),
                              (146,record({2:22,3:"Alpha",7:48})),(146,record({2:23,3:"Beta",7:31}))]
                elif cmd==142:
                    messages=[(142,record({1:record({1:6,2:12,3:"Guest",4:10,5:1,6:1})})),
                              (146,record({2:22,3:"Alpha",7:48})),(146,record({2:23,3:"Beta",7:31}))]
                else:
                    messages=[(cmd,{143:record({1:7,2:22,3:"Alpha",4:48}),144:b"6:Guest:9",145:b"9:23"}[cmd])]
                for code,payload in messages:
                    self.wfile.write(struct.pack("<IH",len(payload)+2,code)+payload)
                if cmd==144:
                    task=record({1:40,2:100})
                    self.wfile.write(struct.pack("<IH",len(task)+2,125)+task)
                self.server.contacts[cmd].set()
                continue
            if cmd==156:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"9:40:100"
                task=record({1:40,2:100})
                self.wfile.write(struct.pack("<IH",len(task)+2,156)+task)
                self.server.cancelled.set()
                assert self.server.invite_duel.wait(15)
                self.wfile.write(struct.pack("<IH",11,50034)+b"75:Leader")
                continue
            if cmd==172:
                query=bytes(v ^ 0x8C for v in packet[7:])
                assert query in (b"9:93:2:8",b"9:93:3:7",b"9:93:9:7",b"9:93:11:7")
                if query==b"9:93:2:8":
                    self.server.contacts[172].set()
                    assert self.server.reinvite.wait(10)
                    reply=b"7:93:9:1"
                elif query==b"9:93:11:7":
                    reply=b"1:9:93:11"
                else:
                    reply=b"7:9:93:3"
                if query!=b"9:93:9:7":
                    self.wfile.write(struct.pack("<IH",len(reply)+2,172)+reply)
                if query in (b"9:93:3:7",b"9:93:9:7"):
                    goods=record({1:93,2:record({1:55,2:106,9:2})})
                    sheet=record({1:7,2:93,3:9,4:goods,5:record({1:93,2:119}),6:record({1:93,2:1})})
                    if query==b"9:93:9:7":
                        sheet+=record({6:record({1:9,2:1})})
                    self.wfile.write(struct.pack("<IH",len(sheet)+2,173)+sheet)
                if query!=b"9:93:2:8":
                    self.server.contacts[query].set()
                continue
            if cmd==175:
                query=bytes(v ^ 0x8C for v in packet[7:])
                if query==b"9:7:93:":
                    tab=record({1:13,2:93,4:"Market",5:record({1:55,2:106,9:2}),6:record({1:55,2:88})})
                    self.wfile.write(struct.pack("<IH",len(tab)+2,176)+tab)
                    reply=b"1:9:7"
                    self.wfile.write(struct.pack("<IH",len(reply)+2,175)+reply)
                    if not self.server.browse_once.is_set():
                        self.server.browse_once.set()
                        continue
                    self.server.contacts[query].set()
                    assert self.server.trade.wait(10)
                    invite=b"8:93:9:1"
                    self.wfile.write(struct.pack("<IH",len(invite)+2,172)+invite)
                    continue
                assert query in (b"9:1:-1:",b"9:3:-1:")
                if query==b"9:1:-1:":
                    tab=record({1:19,2:9})
                    self.wfile.write(struct.pack("<IH",len(tab)+2,176)+tab)
                reply=b"1:9:"+query[2:3]
                self.wfile.write(struct.pack("<IH",len(reply)+2,175)+reply)
                self.server.contacts[query].set()
                continue
            if cmd==237:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"9"
                items = record({1:record({1:1,2:3737,3:3,9:1})}) + record({1:record({1:2,2:100,3:-1,9:5,11:0})})
                self.wfile.write(struct.pack("<IH",len(items)+2,237)+items)
                for code,body in [(138,b"9:10012:65"),(170,b"9:120:100000088")]:
                    self.wfile.write(struct.pack("<IH",len(body)+2,code)+body)
                self.server.sorted_bag.set()
                continue
            if cmd==50130:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"100"
                self.wfile.write(struct.pack("<IH",7,50130)+b"9:100")
                self.server.title_set.set()
                assert self.server.open_store.wait(25)
                items=record({1:record({1:117,2:183,3:-1,7:1,9:4,11:0})})
                self.wfile.write(struct.pack("<IH",len(items)+2,206)+items)
                self.wfile.write(struct.pack("<IH",6,764)+b"9:15")
                continue
            if cmd==762:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"9:-1"
                self.wfile.write(struct.pack("<IH",5,762)+b"9:0")
                self.wfile.write(struct.pack("<IH",6,764)+b"9:14")
                self.server.contacts[762].set()
                continue
            if cmd==244:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"9"
                items=record({1:record({1:117,2:183,3:-1,7:1,9:4,11:1})})
                self.wfile.write(struct.pack("<IH",len(items)+2,244)+items)
                self.server.contacts[244].set()
                assert self.server.open_stones.wait(25)
                window=record({1:"UICrystalStoneSynthesis"})
                self.wfile.write(struct.pack("<IH",len(window)+2,50044)+window)
                continue
            if cmd==50077:
                assert size==7
                self.server.swapped.set()
                continue
            if cmd==151:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"9:4"
                self.wfile.write(struct.pack("<IH",7,151)+b"9:4:8")
                self.wfile.write(struct.pack("<IH",6,152)+b"9:73")
                self.server.contacts[151].set()
                continue
            if cmd==516:
                assert bytes(v ^ 0x8C for v in packet[7:])==record({1:9,3:1,4:1})
                pair=record({1:record({1:40,2:960,3:18,4:10,14:1,16:1})})
                self.wfile.write(struct.pack("<IH",len(pair)+2,50001)+pair)
                self.wfile.write(struct.pack("<IH",5,516)+b"1:9")
                self.server.contacts[516].set()
                continue
            if cmd==50001:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"9:-1"
                pair=record({1:record({1:42,2:960,3:18,4:10,17:record({1:1,2:37})}),2:1})
                self.wfile.write(struct.pack("<IH",len(pair)+2,50001)+pair)
                self.wfile.write(struct.pack("<IH",7,50131)+b"1:100")
                self.server.profile_open.set()
                continue
            if cmd==50048:
                assert bytes(v ^ 0x8C for v in packet[7:])==bytes([8,91,8,92])
                self.wfile.write(struct.pack("<IH",3,50048)+b"1")
                self.server.combined.set()
                assert self.server.hand_in.wait(10)
                name=b"UICrystalStoneSynthesis"
                self.wfile.write(struct.pack("<IH",len(name)+2,50045)+name)
                form=record({1:"Test",2:"Choose",3:"Count",4:"marker"})
                self.wfile.write(struct.pack("<IH",len(form)+2,50078)+form)
                continue
            if cmd==50078:
                payload=decode(bytes(v ^ 0x8C for v in packet[7:]),raw=True)
                assert decode(payload[1],raw=True)[1]==37 and payload[2]==b"marker"
                self.server.items_sent.set()
                window=record({1:"UISplitCrystalStone",2:1}) + record({2:80})
                self.wfile.write(struct.pack("<IH",len(window)+2,50044)+window)
                continue
            if cmd==50049:
                payload=decode(bytes(v ^ 0x8C for v in packet[7:]))
                assert payload=={1:91,2:2**64-2},payload
                self.wfile.write(struct.pack("<IH",3,50049)+b"1")
                self.server.split_done.set()
                assert self.server.open_refine.wait(10)
                gear=record({1:record({1:70,2:3619,3:-1,9:1,10:1})})
                self.wfile.write(struct.pack("<IH",len(gear)+2,237)+gear)
                window=record({1:"UIEquipRefineToFS"})
                self.wfile.write(struct.pack("<IH",len(window)+2,50044)+window)
                continue
            if cmd==50138:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"70"
                self.wfile.write(struct.pack("<IH",3,50138)+b"1")
                self.server.refined.set()
                assert self.server.open_pin.wait(10)
                self.wfile.write(struct.pack("<IH",2,50140))
                continue
            if cmd==50140:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"001002"
                self.server.contacts[50140].set()
                assert self.server.open_signet.wait(10)
                prop = record({1:0,2:"1|10"})
                seal=record({1:53,2:3864,3:-1,9:1,11:0,14:prop})+record({14:record({1:1,2:"2|3"})})
                goods=record({1:seal})+record({1:record({1:71,2:506,3:-1,9:3,11:1})})
                self.wfile.write(struct.pack("<IH",len(goods)+2,237)+goods)
                window=record({1:"UISignetEnhance"})
                self.wfile.write(struct.pack("<IH",len(window)+2,50044)+window)
                continue
            if cmd==50075:
                sent=decode(bytes(v ^ 0x8C for v in packet[7:]))
                assert sent[1]==53 and sent[2]==71 and sent.get(3,0)==0
                changed=record({1:53,2:3864,14:record({1:0,2:"1|13"})})
                self.wfile.write(struct.pack("<IH",len(changed)+2,428)+changed)
                self.wfile.write(struct.pack("<IH",3,50075)+b"1")
                self.server.contacts[50075].set()
                assert self.server.open_enhance.wait(10)
                goods=record({1:record({1:54,2:3141,3:-1,9:1,11:0})})+record({1:record({1:72,2:184,3:-1,9:1,11:1})})
                self.wfile.write(struct.pack("<IH",len(goods)+2,237)+goods)
                window=record({1:"UIEnhance"})
                self.wfile.write(struct.pack("<IH",len(window)+2,50044)+window)
                continue
            if cmd==50047:
                sent=decode(bytes(v ^ 0x8C for v in packet[7:]))
                assert sent[1]==54 and sent[2]==72 and sent.get(3,0)==0
                reply=b"1:9:54:1:1"
                self.wfile.write(struct.pack("<IH",len(reply)+2,163)+reply)
                self.wfile.write(struct.pack("<IH",3,50047)+b"1")
                self.server.contacts[50047].set()
                assert self.server.open_level_up.wait(10)
                gear=record({1:55,2:6784,3:-1,9:1,11:0})
                recipe=record({1:73,2:518,3:-1,9:1,11:1})
                goods=record({1:gear})+record({1:recipe})
                self.wfile.write(struct.pack("<IH",len(goods)+2,237)+goods)
                window=record({1:"UIEquipLevelUp"})
                self.wfile.write(struct.pack("<IH",len(window)+2,50044)+window)
                continue
            if cmd==50137:
                sent=decode(bytes(v ^ 0x8C for v in packet[7:]))
                assert sent=={1:55,2:73,4:8027},sent
                self.wfile.write(struct.pack("<IH",3,50137)+b"1")
                self.server.contacts[50137].set()
                continue
            if cmd==50055:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"1"
                self.server.face_selected.set()
                assert self.server.confirm_face.wait(10)
                self.wfile.write(struct.pack("<IH",5,50055)+b"9:1")
                continue
            if cmd==50035:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"75:1"
                self.server.duel_accepted.set()
                self.wfile.write(struct.pack("<IH",11,50036)+b"75:Leader")
                continue
            if cmd==50046:
                assert returning and size==7
                assert not self.server.dismount.is_set()
                state=b"9:0" if self.server.mount.is_set() else b"9:1"
                self.wfile.write(struct.pack("<IH",len(state)+2,50046)+state)
                if state==b"9:1":
                    self.server.mount.set()
                else:
                    self.server.dismount.set()
                    for signal,change in [(self.server.poison,1),(self.server.cured,0)]:
                        assert signal.wait(10)
                        state=record({1:9,2:21,4:change})+struct.pack("<Bf",29,20.0)
                        self.wfile.write(struct.pack("<IH",len(state)+2,45021)+state)
                    assert self.server.impact.wait(10)
                    sparks=record({1:record({1:1,2:1,3:3000,4:2280,6:9})})
                    self.wfile.write(struct.pack("<IH",len(sparks)+2,45018)+sparks)
                    visual=record({1:45,2:100,3:2800,4:2280,5:3300,6:2280,7:2**64-1,8:220,10:1,12:9})
                    self.wfile.write(struct.pack("<IH",len(visual)+2,45012)+visual)
                    ground=record({1:73,2:100,3:3000,4:2280,6:9})+struct.pack("<Bf",45,10.0)
                    self.wfile.write(struct.pack("<IH",len(ground)+2,50012)+ground+struct.pack("<IH",6,50013)+b"73:1")
                    cast=record({1:9,2:6,3:41,4:3000,5:2280})
                    self.wfile.write(struct.pack("<IH",len(cast)+2,45010)+cast)
                continue
            if cmd==112:
                location=decode(bytes(v ^ 0x8C for v in packet[7:]))
                assert location[1]==9 and location[2] in (1,5,10,55)
                assert location[3]>0 and location[4]>0
                if self.server.stance and self.server.flying.is_set() and (location[3],location[4]) == (5940,3260):
                    if not self.server.landed.is_set():
                        self.server.landed.set()
                        assert self.server.blink.wait(8)
                        data = record({1:9,2:5700,3:3260,5:2}) + struct.pack("<Bf",37,2.0)
                        self.wfile.write(struct.pack("<IH",len(data)+2,45016)+data)
                if self.server.stance and self.server.blink.is_set() and (location[3],location[4]) == (5700,3260):
                    self.server.arrived.set()
                if self.server.stance and self.server.tapped.is_set() and abs(location[3]-5900)<=2 and abs(location[4]-3260)<=2:
                    self.server.walk_complete.set()
                self.server.locations.add(location[2])
                continue
            if cmd==831:
                role,ticks=bytes(v ^ 0x8C for v in packet[7:]).decode().split(":")
                assert role=="9" and int(ticks)>0
                continue
            if cmd==613:
                samples=bytes(v ^ 0x8C for v in packet[7:]).decode().split(":")
                assert len(samples)==3 and samples[0]=="9"
                if not self.server.probes:
                    assert samples[1:]==["0","0"]
                self.server.probes+=1
                self.wfile.write(struct.pack("<IH",3,613)+b"1")
                continue
            if returning:
                body=bytes(v ^ 0x8C for v in packet[7:])
                if cmd==100:
                    fields=body.decode().split(":")
                    assert fields[0]=="7" and fields[2]=="fixture" and fields[3]=="1" and fields[5]=="0"
                elif cmd==104:
                    assert body.startswith(b"7:9:")
                elif cmd==124:
                    self.server.resumed.set()
                    assert self.server.present.wait(12)
                    import io
                    from PIL import Image, ImageDraw
                    image=Image.new("RGB",(240,90),"#273048")
                    ImageDraw.Draw(image).ellipse((91,16,149,74),fill="orange")
                    encoded=io.BytesIO()
                    image.save(encoded,format="PNG")
                    prompt=record({1:encoded.getvalue(),2:"A"})+record({2:"B",3:240,4:90})
                    self.wfile.write(struct.pack("<IH",len(prompt)+2,50153)+prompt)
                    continue
                elif cmd==50153:
                    assert body==b"B"
                    assert not self.server.submitted.is_set()
                    self.server.submitted.set()
                    assert self.server.defeat.wait(5)
                    for op,payload in [(166,record({1:9,2:0,3:60,4:20,5:100,6:90,7:80})),
                                       (50010,record({1:"Hãy chọn cách hồi sinh",2:1}))]:
                        self.wfile.write(struct.pack("<IH",len(payload)+2,op)+payload)
                    continue
                elif cmd==50011:
                    assert body==record({1:2})
                    payload=record({1:9,2:3000,3:2280,4:2,6:90,7:80,8:20})
                    self.wfile.write(struct.pack("<IH",len(payload)+2,119)+payload)
                    self.server.revived.set()
                    assert self.server.open_prompt.wait(16)
                    prompt=record({1:31,2:1,4:"Số lượng",5:"1"})+record({5:"5"})+record({5:"2"})
                    self.wfile.write(struct.pack("<IH",len(prompt)+2,50060)+prompt)
                    continue
                elif cmd==50060:
                    assert body==b"31:1:OK:3"
                    self.server.received.set()
                    for values in [{3:"Chào mừng",4:0},{1:"Peer",2:"Sample",3:"Xin chào",4:7}]:
                        message=record(values)
                        self.wfile.write(struct.pack("<IH",len(message)+2,159)+message)
                    continue
                elif cmd==159:
                    data=decode(body)
                    assert data[1]=="Sample" and data[3]=="hello" and data[4]==5
                    self.server.chat_ok.set()
                    assert self.server.board.wait(12)
                    for op,values in [(50063,{1:20,2:1}),(50061,{1:"Sự kiện",2:"TIME|90",3:"Điểm 8"}),(50062,{1:3})]:
                        message=record(values)
                        self.wfile.write(struct.pack("<IH",len(message)+2,op)+message)
                    continue
                elif cmd==50064:
                    assert not body
                    chart=record({1:record({1:1,2:"Guest",3:18,4:1,5:5,6:80,7:3,8:"A"}),2:"123",3:"90"})+record({1:record({1:9,2:"Sample"})})
                    self.wfile.write(struct.pack("<IH",len(chart)+2,50064)+chart)
                    self.server.chart_ready.set()
                    assert self.server.board_done.wait(12)
                    message=record({1:20,2:0})
                    self.wfile.write(struct.pack("<IH",len(message)+2,50063)+message)
                    assert self.server.invite.wait(12)
                    message=b"4:75:Leader"
                    self.wfile.write(struct.pack("<IH",len(message)+2,50016)+message)
                    continue
                elif cmd==50018 and body==b"25|4":
                    assert self.server.joined.is_set()
                    self.server.approved.set()
                    continue
                elif cmd==50018:
                    assert body==b"-1|4"
                    members=[{2:75,3:"Leader",7:18,11:40,12:100},{2:9,3:"Sample",7:12,11:90,12:100}]
                    message=record({1:4,2:75})+b"".join(record({3:record(person)}) for person in members)
                    self.wfile.write(struct.pack("<IH",len(message)+2,50018)+message)
                    self.server.joined.set()
                    continue
                elif cmd==50025:
                    assert not body
                    self.wfile.write(struct.pack("<IH",3,50025)+b"9")
                    self.server.departed.set()
                    continue
                elif cmd==23:
                    continue
                else:
                    assert cmd in (105,106,688),cmd
            if cmd == 100:
                fields = bytes(v ^ 0x8C for v in packet[7:]).decode().split(":")
                assert fields[1] == "test" and fields[5] == "0"
            if cmd == 101:
                assert bytes(v ^ 0x8C for v in packet[7:])==b"7:7"
            if cmd == 23:
                data = decode(bytes(v ^ 0x8C for v in packet[7:]))
                assert data[1] == 9 and data[2] == 1 and data[4] > 0
                first = not self.server.beat.is_set()
                if first:
                    self.server.initial_time = data[4]
                else:
                    assert data[4] - self.server.previous_time >= 60000 * 10000
                self.server.previous_time = data[4]
                self.server.beat.set()
                now = 1000000 + (data[4] - self.server.initial_time) // 10000
                payload = record({1: 9, 2: 1, 3: now, 4: data[4]})
                self.wfile.write(struct.pack("<IH", len(payload) + 2, 23) + payload)
                if not first:
                    print("PASS periodic heartbeat at", now, flush=True)
                    continue
                learning = record({1:4,2:record({1:123,2:2,3:5})})
                if self.server.stance:
                    learning += record({2:record({1:124,2:10,3:1})})
                timer = record({1:2,2:1000000,3:25000})
                for op,payload in ((45000,learning),(45011,timer)):
                    self.wfile.write(struct.pack("<IH",len(payload)+2,op)+payload)
                for skill in (1401,101):
                    body=record({1:9,2:skill,3:140,4:1000000,5:65000,6:1,7:1,8:"4353_8_25_45_0"})
                    self.wfile.write(struct.pack("<IH",len(body)+2,45015)+body)
                if self.server.shop_only:
                    assert self.server.open_shop.wait(20)
                    offer=record({1:33,2:3141,13:-1})
                    tab=record({1:"Store",2:25,3:offer,7:"2099-01-01 00:00:00"})
                    self.wfile.write(struct.pack("<IH",len(tab)+2,50032)+tab)
                    continue
                if self.server.materials_only:
                    assert self.server.open_stones.wait(25)
                    window=record({1:"UICrystalStoneSynthesis"})
                    self.wfile.write(struct.pack("<IH",len(window)+2,50044)+window)
                    continue
                if self.server.stance:
                    continue
                if self.server.people_only:
                    message = record({1:"Peer", 3:'<link="ITEM_37"><color=#ffaa00>Bánh ngô</color></link>', 4:5,
                                      5:record({1:37,2:106,3:-1,9:1,11:5})})
                    self.wfile.write(struct.pack("<IH",len(message)+2,159)+message)
                    continue
                if self.server.skills_only:
                    self.send_school()
                    continue
                if self.server.welfare_only or self.server.mail_only:
                    continue
                assert self.server.modify_bag.wait(30)
                self.wfile.write(struct.pack("<IH",5,45024)+b"101")
                for skill in (1401,101):
                    body=record({1:9,2:skill,3:140,7:0})
                    self.wfile.write(struct.pack("<IH",len(body)+2,45015)+body)
                for delta in [{2:3,3:2,4:-1,6:5,7:2,8:1},{2:4,3:3,4:-1,6:0,7:1}]:
                    body = record(delta)
                    self.wfile.write(struct.pack("<IH",len(body)+2,131)+body)
                continue
            if self.server.stance and cmd == 50008:
                fields = decode(bytes(v ^ 0x8C for v in packet[7:]))
                assert (fields[2],fields[3],fields[4]) == (5700,3260,8) and fields[5]>0,fields
                assert not self.server.seated.is_set()
                data = record({1:9,2:6,3:5700,4:3260,5:8})
                self.wfile.write(struct.pack("<IH",len(data)+2,50007)+data)
                self.server.seated.set()
                continue
            if self.server.stance and cmd == 45009:
                fields = decode(bytes(v ^ 0x8C for v in packet[7:]))
                assert self.server.seated.is_set() and not self.server.flying.is_set()
                assert (fields[1],fields[4],fields[5]) == (10,5700,3260),fields
                data = record({1:9,2:5940,3:3260,5:0}) + struct.pack("<Bf",37,3.0)
                self.wfile.write(struct.pack("<IH",len(data)+2,45020)+data)
                self.server.flying.set()
                continue
            if cmd == 45009:
                fields = decode(bytes(v ^ 0x8C for v in packet[7:]))
                assert fields[1]==2 and fields[3]==490 and fields[4]==5700 and fields[5]==3260,fields
                attacks += 1
                assert attacks<=2
                result = record({1:3 if attacks==1 else 17})
                self.wfile.write(struct.pack("<IH",len(result)+2,45009)+result)
                if attacks==1:
                    self.server.rejected.set()
                else:
                    action=record({1:9,2:6,3:2,4:5700,5:3260})
                    self.wfile.write(struct.pack("<IH",len(action)+2,45010)+action)
                    result=record({1:9,2:490,3:5,4:38,5:50})
                    batch=record({1:record({1:490,2:9,3:4,4:12,5:30})})
                    for code, data in ((45014,result),(45022,batch)):
                        self.wfile.write(struct.pack("<IH",len(data)+2,code)+data)
                continue
            if cmd in (107, 413):
                data = decode(bytes(v ^ 0x8C for v in packet[7:]))
                if self.server.stance and cmd==413:
                    assert abs(data[2]-5900)<=2 and abs(data[3]-3260)<=2,data
                    if self.server.lock_probe.is_set():
                        self.server.lock_stop.set()
                    continue
                if self.server.stance and cmd==107:
                    assert self.server.arrived.is_set() and not self.server.tapped.is_set(),data
                    assert abs(data[4]-5900)<=2 and abs(data[5]-3260)<=2,data
                    assert data[6].endswith(f"|{data[4]}_{data[5]}"),data
                    self.server.tapped.set()
                    continue
                if cmd == 107 and visits==6:
                    assert 2980<=data[4]<=3020 and 2270<=data[5]<=2310,data
                    self.server.map_walk.set()
                    assert self.server.disconnect.wait(10)
                    return
                if cmd == 107 and self.server.relocate.is_set():
                    if self.server.resident and self.server.quest_route.is_set():
                        assert (data[4],data[5]) == (4825,3270),data
                        assert not self.server.approached.is_set()
                        self.server.approached.set()
                        continue
                    assert (data[4],data[5]) == (4750,3270)
                    assert data[6].endswith("|4750_3270")
                    self.server.quest_route.set()
                    continue
                self.server.commands.append((cmd, data))
                print("MOVE", cmd, data, flush=True)
                if cmd == 413:
                    self.server.stopped.set()
                    assert self.server.warp.wait(10)
                    leave = b"37:0"
                    self.wfile.write(struct.pack("<IH", len(leave) + 2, 127) + leave)
                    # Turn north on the server, then correct to a nearby point.
                    for op, fields in [
                        (166, {1: 9, 2: 45, 3: 60, 4: 20, 5: 100, 6: 90, 7: 80}),
                        (45019, {1: 9, 2: 12}),
                        (107, {1: 9, 2: data[2], 3: 3260, 4: data[2], 5: 3320,
                               6: f"{data[2]}_3260|{data[2]}_3320", 7: 3}),
                    ]:
                        payload = record(fields)
                        self.wfile.write(struct.pack("<IH", len(payload) + 2, op) + payload)
                    assert self.server.correct.wait(10)
                    payload = record({1: 9, 2: data[2], 3: 3260, 5: 12, 6: 0})
                    self.wfile.write(struct.pack("<IH", len(payload) + 2, 413) + payload)
                    assert self.server.relocate.wait(15)
                    npc = record({1: 621, 2: 3571, 3: "Guide", 5: 4870 if self.server.resident else 4750, 6: 3270, 7: 1})
                    self.wfile.write(struct.pack("<IH", len(npc) + 2, 408) + npc)
                    continue
                continue
            if cmd==50150:
                assert len(packet)==7
                markers = b"".join(record({1:record({1:title,2:x,3:4600,4:boss,5:pillar})})
                                   for title,x,boss,pillar in [("Elite",1100,0,0),("Boss",3650,1,1),("Pillar",6240,0,1)])
                self.wfile.write(struct.pack("<IH",len(markers)+2,50150)+markers)
                continue
            if cmd == 50123:
                assert len(packet)==7
                owners = b"".join(record({1:record({1:12,2:"Sample",3:code,4:"#22ccaa",5:kind,6:8})}) for code,kind in [(90,1),(91,2)])
                self.wfile.write(struct.pack("<IH",len(owners)+2,50123)+owners)
                continue
            if cmd == 50041:
                assert visits == 6 and bytes(v ^ 0x8C for v in packet[7:]) == b"780"
                data = record({1:1})+struct.pack("<BfBf",21,8.0,29,2.0)+record({4:"Đang thu thập"})
                self.wfile.write(struct.pack("<IH",len(data)+2,50042)+data)
                assert self.server.cancel.wait(10)
                for op, data in [(50042,record({1:2})),(50040,b"780:55"),(139,b"74:199:-1:0:0")]:
                    self.wfile.write(struct.pack("<IH",len(data)+2,op)+data)
                continue
            if cmd == 50038:
                data = decode(bytes(v ^ 0x8C for v in packet[7:]))
                assert visits == 4 and data == {1:5,2:(1<<64)-1,3:1}, data
                self.server.travel.set()
                payload = record({1:9,3:5,4:5590,5:2290,7:-1})
                self.wfile.write(struct.pack("<IH",len(payload)+2,123)+payload)
                continue
            if cmd == 50004 and visits == 5:
                if self.server.arrival.is_set():
                    assert bytes(v ^ 0x8C for v in packet[7:]) == b"623"
                    self.server.pickup.set()
                    payload = record({1:9,3:55,4:2881,5:2288,7:-1})
                    self.wfile.write(struct.pack("<IH",len(payload)+2,123)+payload)
                    continue
                assert bytes(v ^ 0x8C for v in packet[7:]) == b"622"
                for op, data in [(409,b"622:5"),(139,b"72:101:-2:0:0")]:
                    self.wfile.write(struct.pack("<IH",len(data)+2,op)+data)
                self.server.arrival.set()
                assert self.server.delayed.wait(10)
                time.sleep(0.7)
                npc = record({1:623,2:3571,3:"Guide",5:5590,6:2290,7:5})
                self.wfile.write(struct.pack("<IH",len(npc)+2,408)+npc)
                continue
            if cmd == 50004:
                assert bytes(v ^ 0x8C for v in packet[7:]) == b"621"
                assert self.server.quest_route.is_set()
                assert not self.server.resident or self.server.approached.is_set()
                response = record({1: 67, 2: 621, 3: "Chào thiếu hiệp.", 4: record({1: 12, 2: "Tiếp tục"}), 5: record({1: 100, 2: 3})})
                self.wfile.write(struct.pack("<IH",len(response)+2,50005)+response)
                self.server.talk.set()
                continue
            if cmd == 50006:
                answer = decode(bytes(v ^ 0x8C for v in packet[7:]))
                assert answer == {1: 67, 2: 621, 3: 12}
                self.wfile.write(struct.pack("<IH",2,50033))
                self.server.answered.set()
                if self.server.resident:
                    return
                assert self.server.confirm.wait(10)
                # A server relocation puts the player in the real portal radius.
                payload = record({1: 9, 3: 1, 4: 9070, 5: 430, 7: -1})
                self.wfile.write(struct.pack("<IH", len(payload) + 2, 123) + payload)
                continue
            if cmd == 123:
                data = decode(bytes(v ^ 0x8C for v in packet[7:]))
                print("PORTAL", data, flush=True)
                assert visits == 2
                assert data == {1: 9, 2: 1, 3: 10, 4: 1330, 5: 2530}
                payload = record({**data, 6: 3, 7: -1})
                self.wfile.write(struct.pack("<IH", len(payload) + 2, 123) + payload)
                self.server.accepted.set()
                continue
            if cmd == 688:
                assert bytes(v ^ 0x8C for v in packet[7:]).startswith(b"9:")
                continue
            if cmd == 124:
                assert len(packet) == 7
                if visits == 3:
                    self.server.finished.set()
                    assert self.server.dispatch.wait(12)
                    payload = record({1:9,3:10,4:3510,5:4070,7:-1})
                    self.wfile.write(struct.pack("<IH",len(payload)+2,123)+payload)
                    continue
                if visits == 6:
                    actor=record({1:624,2:1542,3:"Visitor",5:3101,6:2268,7:55})
                    self.wfile.write(struct.pack("<IH",len(actor)+2,408)+actor)
                    for op, data in [(125,record({1:74,2:199})),(50039,record({1:780,2:1552,3:"Herb",4:2881,5:2288}))]:
                        self.wfile.write(struct.pack("<IH",len(data)+2,op)+data)
                    continue
                if visits == 4:
                    continue
                if visits == 5:
                    npc = record({1:622,2:3571,3:"Guide",5:5590,6:2290,7:5})
                    self.wfile.write(struct.pack("<IH",len(npc)+2,408)+npc)
                    continue
                if visits == 2:
                    continue
                self.server.entered.set()
                enemy=record({1:490,2:"Target",6:5810,7:3260,9:100,10:100,11:1,12:1})
                self.wfile.write(struct.pack("<IH",len(enemy)+2,122)+enemy)
                quest = record({1: 72, 2: 101})
                self.wfile.write(struct.pack("<IH", len(quest) + 2, 125) + quest)
                visitor = record({2: 37, 3: "Scout", 8: 5470, 9: 3190, 11: 80, 12: 80, 14: 10, 24: 1})
                self.wfile.write(struct.pack("<IH", len(visitor) + 2, 110) + visitor)
                payload = record({1: 95, 2: 1825, 3: "Visitor", 5: 5790, 6: 3200, 7: 1})
                self.wfile.write(struct.pack("<IH", len(payload) + 2, 408) + payload)
                continue
            if cmd == 106:
                visits += 1
                if visits == 3:
                    assert self.server.accepted.is_set()
                    assert self.server.resume.wait(10)
            payload = replies[cmd]
            if cmd == 104:
                time.sleep(0.8)
            packet = struct.pack("<IH", len(payload) + 2, cmd) + payload
            if cmd == 104:
                item = record({1:9,2:3,3:100,5:1,11:1,13:-1})
                packet += (struct.pack("<IH",len(item)+2,130)+item)*2
            self.wfile.write(packet)


def decode(data,raw=False,first=False):
    result = {}
    stream = iter(data)

    def varint(byte):
        value = byte & 127
        shift = 7
        while byte >= 128:
            byte = next(stream)
            value |= (byte & 127) << shift
            shift += 7
        return value

    for byte in stream:
        key = varint(byte)
        value = varint(next(stream))
        if key % 8 == 2:
            value = bytes(next(stream) for _ in range(value))
            if not raw:
                value=value.decode()
        else:
            assert key % 8 == 0
        if not first or key >> 3 not in result:
            result[key >> 3] = value
    return result


class CheckedServer(ThreadingTCPServer):
    def handle_error(self, request, client_address):
        self.failed.set()
        super().handle_error(request, client_address)


def arguments(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    selection = parser.add_mutually_exclusive_group()
    for flag, description in [
        ("creation", "create a role and enter the newest slot"),
        ("stance", "sit, jump, and report the landing point"),
        ("resident", "follow the marker and approach a displaced NPC"),
        ("skills", "reset shortcuts, equip an aura and allocate a skill point"),
        ("mail", "read a letter, inspect the attachment, claim and delete"),
        ("materials", "combine, submit, split, refine and enhance"),
        ("items", "open the bag and inspect an item"),
        ("people", "voice panel, equipment, ranking, friends and invitations"),
        ("shop", "buy, sell and recover item 37 at the NPC"),
        ("welfare", "open all six welfare tabs and collect each reward"),
        ("baseline", "reproduce the old single-map limitation"),
    ]:
        selection.add_argument("--"+flag, action="store_true", help=description)
    parser.add_argument("--evidence", type=Path, default=Path("out"), help="directory for journey screenshots")
    return parser.parse_args(argv)


def run():
    options = arguments()
    if not DEVICE.startswith("emulator-") or not DEVICE.removeprefix("emulator-").isdecimal():
        raise SystemExit("Set ANDROID_SERIAL to a disposable Android emulator.")
    if not __debug__:
        raise SystemExit("This test requires Python assertions.")
    evidence = options.evidence
    evidence.mkdir(parents=True,exist_ok=True)
    with ExitStack() as stack:
        root = Path(stack.enter_context(tempfile.TemporaryDirectory()))
        settings = {"trace_visual":True,"login_marker": "sample", "verify_marker": "sample"}
        for key, server in [
            ("sdk_port", ThreadingHTTPServer((HOST, 0), Account)),
            ("game_port", CheckedServer((HOST, 0), Game)),
        ]:
            if key == "game_port":
                game = server
                server.stance = options.stance
                server.seated = threading.Event()
                server.flying = threading.Event()
                server.landed = threading.Event()
                server.blink = threading.Event()
                server.arrived = threading.Event()
                server.tapped = threading.Event()
                server.walk_complete = threading.Event()
                server.lock_probe = threading.Event()
                server.lock_stop = threading.Event()
                server.resident = options.resident
                server.approached = threading.Event()
                server.skills_only = options.skills
                server.mail_only = options.mail
                server.materials_only = options.materials
                server.shop_only = options.shop
                server.welfare_only = options.welfare
                server.welfare_opens = []
                server.located = threading.Event()
                server.people_only = options.people
                server.equipment = threading.Event()
                server.creation = options.creation
                if options.creation:
                    server.device_model = adb("shell", "getprop", "ro.product.model").decode().strip()
                server.created = threading.Event()
                entered = threading.Event()
                server.failed = failed = threading.Event()
                server.entered = entered
                server.beat = beat = threading.Event()
                server.correct = correct = threading.Event()
                server.relocate = relocate = threading.Event()
                server.quest_route = quest_route = threading.Event()
                server.answered = answered = threading.Event()
                server.talk = talk = threading.Event()
                server.confirm = confirm = threading.Event()
                server.warp = warp = threading.Event()
                server.accepted = accepted = threading.Event()
                server.resume = resume = threading.Event()
                server.dispatch = dispatch = threading.Event()
                server.travel = travel = threading.Event()
                server.delayed = delayed = threading.Event()
                server.cancel = cancel = threading.Event()
                server.pickup = pickup = threading.Event()
                server.arrival = arrival = threading.Event()
                server.finished = finished = threading.Event()
                server.modify_bag = modify_bag = threading.Event()
                server.rejected = rejected = threading.Event()
                server.commands = commands = []
                server.stopped = stopped = threading.Event()
                server.map_walk = map_walk = threading.Event()
                server.disconnect = disconnect = threading.Event()
                server.present = present = threading.Event()
                server.defeat = defeat = threading.Event()
                server.open_prompt = open_prompt = threading.Event()
                server.invite = invite = threading.Event()
                server.joined = joined = threading.Event()
                server.ask_team = threading.Event()
                server.approved = threading.Event()
                server.rank_pages = rank_pages = [threading.Event(),threading.Event()]
                server.found_player = found_player = threading.Event()
                server.detail = detail = threading.Event()
                server.spawn = spawn = threading.Event()
                server.run_unit = run_unit = threading.Event()
                server.stop_unit = stop_unit = threading.Event()
                server.cancelled = threading.Event()
                server.invite_duel = threading.Event()
                server.profile_open = threading.Event()
                server.sorted_bag = threading.Event()
                server.swapped = threading.Event()
                server.title_set = threading.Event()
                server.face_selected = threading.Event()
                server.confirm_face = threading.Event()
                server.open_enhance = threading.Event()
                server.open_level_up = threading.Event()
                server.open_signet = threading.Event()
                server.open_pin = threading.Event()
                server.open_store = threading.Event()
                server.open_stones = threading.Event()
                server.combined = threading.Event()
                server.hand_in = threading.Event()
                server.items_sent = threading.Event()
                server.split_done = threading.Event()
                server.open_refine = threading.Event()
                server.refined = threading.Event()
                server.duel_accepted = threading.Event()
                server.directory = threading.Event()
                server.recruit = threading.Event()
                server.school = threading.Event()
                server.open_shop = threading.Event()
                server.browse_once = threading.Event()
                server.trade = threading.Event()
                server.reinvite = threading.Event()
                server.shell_steps = [threading.Event() for _ in range(3)]
                server.shell_count = 0
                server.show_rounds = threading.Event()
                server.steps = 0
                server.stages = [threading.Event(),threading.Event()]
                server.show_draw = threading.Event()
                server.drawing = threading.Event()
                server.rewarded = threading.Event()
                server.prays = 0
                server.blessing = [threading.Event() for _ in range(3)]
                server.bought = threading.Event()
                server.sold = threading.Event()
                server.recovered = threading.Event()
                server.contacts = {cmd:threading.Event() for cmd in (50047,50075,50137,50140,244,762,151,516,172,b"9:93:3:7",b"9:93:9:7",b"9:93:11:7",b"9:7:93:",b"9:1:-1:",b"9:3:-1:",b"25_0",b"25_1",45001,45002,45003,50200,128,50043,850,851,637,638,541,542,543,544,553,554,634,635,50109,50117,50105,50102,50101,50090,50092,50085,50083,*range(142,146),*range(365,369))}
                server.mount = threading.Event()
                server.poison = threading.Event()
                server.cured = threading.Event()
                server.impact = threading.Event()
                server.dismount = threading.Event()
                server.quick_cleared = threading.Event()
                server.auto_saved = threading.Event()
                server.auto_payload = None
                server.saved = threading.Event()
                server.display_saved = threading.Event()
                server.show_area = threading.Event()
                server.show_drop = threading.Event()
                server.taken = threading.Event()
                server.hide_area = threading.Event()
                server.consumed = threading.Event()
                server.probes = 0
                server.locations = set()
                server.strike = strike = [threading.Event(),threading.Event()]
                server.fall = fall = threading.Event()
                server.return_unit = return_unit = threading.Event()
                server.departed = departed = threading.Event()
                server.board = board = threading.Event()
                server.chart_ready = threading.Event()
                server.board_done = board_done = threading.Event()
                server.chat_ok = chat_ok = threading.Event()
                server.received = received = threading.Event()
                server.revived = revived = threading.Event()
                server.submitted = submitted = threading.Event()
                server.resumed = resumed = threading.Event()
            stack.enter_context(server)
            server.daemon_threads = True
            threading.Thread(target=server.serve_forever, daemon=True).start()
            stack.callback(server.shutdown)
            port = server.server_address[1]
            settings[key] = port
            if key=="game_port":
                settings["forwards"] = {"7":port}
            adb("reverse", f"tcp:{port}", f"tcp:{port}")
            stack.callback(adb, "reverse", "--remove", f"tcp:{port}")
        config = root / "config.json"
        config.write_text(json.dumps(settings))
        assert Path("out/http/mode").read_text().strip() == "v2"
        server = subprocess.Popen(
            [sys.executable, "scripts/serve.py"],
            env={**os.environ, "SESSION_CONFIG": str(config)},
        )
        stack.callback(server.wait)
        stack.callback(server.terminate)
        time.sleep(0.4)
        assert server.poll() is None
        from urllib.request import ProxyHandler, build_opener
        origin = build_opener(ProxyHandler({}))
        for index in ("auras", "spells", "spell-audio", "cast-audio"):
            path = f"regions/{index}.json"
            with origin.open(f"http://127.0.0.1:41980/{path}", timeout=5) as response:
                assert response.read() == (Path("out") / path).read_bytes(), index
        print("PASS effect and audio indexes served unchanged")
        adb("reverse", "tcp:41980", "tcp:41980")
        adb("shell", "am", "force-stop", PKG)
        # A long-running emulator can reuse a PID from an older APK.
        since = adb("shell", "date", "+%s.%3N").decode().strip()
        adb("shell", "am", "start", "-n", PKG + "/com.godot.game.GodotAppLauncher")
        time.sleep(1)
        pid = adb("shell", "pidof", PKG).decode().strip()

        def wait(token, after=""):
            for _ in range(160):
                log = adb("logcat", "-d", "-T", since, "--pid=" + pid, "-s", "godot").decode()
                assert "SCRIPT ERROR" not in log, log
                if token in (log.partition(after)[2] if after else log):
                    return
                time.sleep(0.25)
            raise RuntimeError(log)

        def wait_picture():
            from io import BytesIO
            from PIL import Image
            # The release APK omits debug traces. Detect the fixture displayed by the client.
            for _ in range(8):
                image = Image.open(BytesIO(adb("exec-out","screencap","-p"))).convert("RGB")
                r,g,b = image.getpixel((960,500))
                if r>240 and 145<g<185 and b<20:
                    return
                time.sleep(0.2)
            raise AssertionError("Challenge picture was not drawn")

        def wait_change(previous, rect):
            from io import BytesIO
            from PIL import Image, ImageChops, ImageStat
            with Image.open(evidence / f"region-{previous}.png") as file:
                base = file.crop(rect).convert("RGB")
            for _ in range(6):
                with Image.open(BytesIO(adb("exec-out","screencap","-p"))) as file:
                    current = file.crop(rect).convert("RGB")
                if sum(ImageStat.Stat(ImageChops.difference(base,current)).mean)>30:
                    return
                time.sleep(0.15)
            raise AssertionError("No visible transition after "+previous)

        def capture(name):
            (evidence / f"region-{name}.png").write_bytes(
                adb("exec-out", "screencap", "-p")
            )

        wait("VILLAGE_READY")
        time.sleep(0.6)
        capture("guest")
        for y,submit_y,page in [(545,812,"register"),(656,661,"recover")]:
            adb("shell","input","tap","536",str(y))
            wait_change("guest",(600,180,1320,690))
            time.sleep(0.35)
            adb("shell","input","tap","960",str(submit_y))
            time.sleep(0.35)
            capture(page)
            adb("shell","input","tap","536","435")
            time.sleep(0.25)
        print("PASS open both account forms, reject blank fields, return to login")
        adb("shell", "input", "tap", "960", "702")
        wait("SERVER_LIST_READY")
        time.sleep(0.4)
        capture("recent")
        adb("shell","input","tap","1262","597")
        time.sleep(0.5)
        capture("servers")
        adb("shell","input","tap","1375","313")
        wait("SERVER_UNAVAILABLE")
        time.sleep(0.4)
        capture("maintenance")
        adb("shell","input","tap","960","665")
        time.sleep(0.25)
        adb("shell","input","tap","865","313")
        wait("SESSION cmd=101")
        time.sleep(1.1)
        capture("roster")
        if game.creation:
            adb("shell","input","tap","157","494")
            wait("SESSION cmd=40000")
            time.sleep(0.8)
            adb("shell","input","tap","116","979")
            time.sleep(0.45)
            adb("shell","input","tap","960","1025")
            time.sleep(0.5)
            adb("shell","input","text","Newhero")
            time.sleep(0.25)
            if "mInputShown=true" in adb("shell","dumpsys","input_method").decode():
                adb("shell","input","keyevent","4")
                time.sleep(0.5)
            capture("create-female")
            adb("shell","input","tap","1704","1007")
            assert game.created.wait(8) and not failed.is_set()
            print("PASS Android creation via empty slot, first village, female, name, enter newest role")
            return
        adb("shell", "input", "tap", "1808", "1035")
        time.sleep(0.25)
        capture("loading")
        if options.baseline:
            wait("SESSION cmd=104")
            time.sleep(1)
            assert b"ENTER_OK" not in adb("logcat", "-d", "-T", since, "--pid=" + pid, "-s", "godot")
            capture("before")
            print("REPRO baseline stops after command 104 for map 1")
            return
        wait("ENTER_OK map=1 spawn=(5700.0, 3260.0)")
        wait(json.loads(Path("out/regions/music.json").read_text())["1"]["url"])
        time.sleep(1)
        assert entered.wait(3)
        assert not beat.wait(2)
        assert beat.wait(12)
        wait("STATUS_COUNT 2")
        wait("VISUAL aura low=")
        trace=adb("logcat", "-d", "-T", since, "--pid=" + pid, "-s", "godot").decode()
        if "VISUAL aura low=0" in trace:
            wait(json.loads(Path("out/regions/auras.json").read_text())["140"]["item"]["url"])
            print("PASS 45015 actor animation 140")
        else:
            print("PASS 45015 omitted on low FPS")
        capture("ready")
        if options.stance:
            adb("shell","input","tap","867","207")
            time.sleep(0.6)
            capture("radar-folded")
            adb("shell","input","tap","867","33")
            time.sleep(0.6)
            capture("radar-restored")
            from PIL import Image, ImageChops, ImageStat
            def radar_image(label):
                with Image.open(evidence / ("region-" + label + ".png")) as img:
                    return img.crop((790,12,942,170)).convert("RGB")
            before = radar_image("ready")
            folded = radar_image("radar-folded")
            restored = radar_image("radar-restored")
            def distance(left,right):
                return sum(ImageStat.Stat(ImageChops.difference(left,right)).mean)/3
            assert distance(before,folded)>10 and distance(before,restored)<distance(before,folded)/2
            print("PASS Android fold and restore radar")
            # Fold the shortcut bar before photographing the airborne model.
            adb("shell","input","tap","1607","265")
            time.sleep(0.6)
            adb("shell","input","tap","60","1029")
            assert game.seated.wait(5)
            wait(json.loads(Path("out/regions/layers-SitDown.json").read_bytes())["Female/Armor/armor00"]["6"]["url"])
            time.sleep(1.5)
            capture("seated")
            adb("shell","input","tap","1452","554")
            assert game.flying.wait(5)
            wait(json.loads(Path("out/regions/layers-JumpFly.json").read_bytes())["Female/Armor/armor00"]["6"]["url"])
            time.sleep(1.05)
            capture("flight")
            assert game.landed.wait(8)
            capture("landed")
            game.blink.set()
            time.sleep(0.8)
            capture("blink")
            assert game.arrived.wait(8)
            capture("returned")
            time.sleep(0.4)
            adb("shell","input","tap","1260","606")
            assert game.tapped.wait(5)
            wait(json.loads(Path("out/regions/auras.json").read_text())["75"]["item"]["url"])
            capture("ground")
            assert game.walk_complete.wait(8)
            capture("before-lock")
            adb("shell","input","tap","671","899")
            time.sleep(0.4)
            game.lock_probe.set()
            adb("shell","input","swipe","245","859","115","859","900")
            assert game.lock_stop.wait(5) and not failed.is_set()
            capture("locked")
            adb("shell","input","tap","671","899")
            print("PASS Android lock joystick, no extra route, release 413 at 5900,3260")
            print("PASS Android ground press to 5900,3260 via 107 and marker 75")
            assert not failed.is_set()
            print("PASS Android sit 50008/50007, skill 10, flight 45020, blink 45016 and both destinations via 112")
            return
        def friends_tap(x,y,cmd):
            adb("shell","input","tap",str(x),str(y))
            if cmd:
                assert game.contacts[cmd].wait(5)
            time.sleep(0.5)

        def tooltip(name=None,action=False):
            from io import BytesIO
            from PIL import Image
            from tooltip_probe import locate
            # Reuse journey captures. Only an uncaptured item action needs a frame.
            source = (evidence / f"region-{name}.png") if name else BytesIO(adb("exec-out","screencap","-p"))
            with Image.open(source) as shot:
                point = locate(shot, action=action)
            assert point, f"Missing tooltip for {name or 'item action'}"
            return point

        def check_food_preview(name, visible):
            from PIL import Image
            from tooltip_probe import food_preview
            with Image.open(evidence / f"region-{name}.png") as shot:
                assert food_preview(shot)==visible, name

        def mail_journey():
            bottom_tap("toggle")
            friends_tap(*BOTTOM_TAPS["mail"], 365)
            capture("inbox")
            friends_tap(490,308,366)
            capture("letter")
            friends_tap(900,681,None)
            capture("letter-item")
            check_food_preview("letter",False)
            check_food_preview("letter-item",True)
            friends_tap(*tooltip("letter-item"),None)
            print("PASS inspect mail template 106 before claim")
            friends_tap(956,828,367)
            capture("received")
            check_food_preview("received",False)
            friends_tap(1417,828,368)
            capture("empty-inbox")
            friends_tap(1430,233,None)
            print("PASS mailbox read, claim and delete")

        if game.mail_only:
            mail_journey()
            assert not failed.is_set()
            return

        def skills_journey():
            capture("before-school")
            game.school.set()
            time.sleep(0.8)
            capture("school")
            friends_tap(1449,859,None)
            capture("bindings")
            friends_tap(1405,693,45002)
            assert game.contacts[45003].wait(5)
            friends_tap(704,675,None)
            capture("aura-picker")
            friends_tap(1214,742,b"25_0")
            friends_tap(1492,153,None)
            capture("aura-equipped")
            friends_tap(1828,697,b"25_1")
            capture("aura-enabled")
            bottom_tap("toggle")
            friends_tap(*BOTTOM_TAPS["skills"], None)
            friends_tap(808,182,None)
            capture("skills")
            friends_tap(892,364,None)
            capture("allocated")
            friends_tap(1596,962,45001)
            capture("saved-skills")
            friends_tap(1704,89,None)
            bottom_tap("toggle")
            print("PASS reset shortcuts 45002, equip and enable aura 45003, skill point 45001")

        if options.skills:
            skills_journey()
            assert not failed.is_set()
            return

        def materials_journey(previous):
            game.open_stones.set()
            wait_change(previous,(360,180,1500,880))
            capture("gems")
            # Bag indices 10 and 11 retain their positions after placing a stone.
            for y in (439,579):
                friends_tap(1343,y,None)
                friends_tap(*tooltip(action=True),None)
            capture("gem-preview")
            friends_tap(1168,992,None)
            assert game.combined.wait(5)
            capture("gem-done")
            game.hand_in.set()
            time.sleep(0.8)
            capture("hand-in")
            # Slot 5 in the four-row bag, item card action, then confirm.
            friends_tap(1177,357,None)
            friends_tap(*tooltip(action=True),None)
            capture("placed")
            friends_tap(1458,910,None)
            assert game.items_sent.wait(5)
            time.sleep(0.5)
            friends_tap(1343,439,None)
            friends_tap(*tooltip(action=True),None)
            capture("separation")
            friends_tap(1156,990,None)
            assert game.split_done.wait(5)
            capture("separated")
            game.open_refine.set()
            time.sleep(0.7)
            friends_tap(1065,201,None)
            friends_tap(*tooltip(action=True),None)
            capture("refine")
            friends_tap(1511,954,None)
            assert game.refined.wait(5)
            capture("refined")
            game.open_pin.set()
            wait_change("refined",(25,190,245,580))
            capture("secondary-prompt")
            friends_tap(960,598,None)
            adb("shell","input","text","001002")
            time.sleep(.35)
            if "mInputShown=true" in adb("shell","dumpsys","input_method").decode():
                adb("shell","input","keyevent","4")
                time.sleep(.4)
            capture("secondary-filled")
            friends_tap(791,725,50140)
            print("PASS 50140 masked prompt and leading zeros")
            friends_tap(1497,182,None)
            game.open_signet.set()
            time.sleep(.8)
            capture("signet")
            for y in (192,332):
                friends_tap(1068,y,None)
                friends_tap(*tooltip(action=True),None)
            capture("signet-offer")
            friends_tap(1545,958,50075)
            capture("signet-applied")
            friends_tap(1704,49,None)
            print("PASS 50075 signet and 428 authoritative update")
            game.open_enhance.set()
            time.sleep(.8)
            capture("enhance")
            for y in (159,299):
                friends_tap(1063,y,None)
                friends_tap(*tooltip(action=True),None)
            capture("enhance-offer")
            friends_tap(1168,992,50047)
            capture("enhance-applied")
            friends_tap(1704,49,None)
            print("PASS 50047 equipment and 163 server level")
            capture("level-up-closed")
            game.open_level_up.set()
            wait_change("level-up-closed",(256,110,930,560))
            capture("level-up")
            for y in (200,340):
                friends_tap(1054,y,None)
                friends_tap(*tooltip(action=True),None)
            capture("level-up-first")
            friends_tap(355,239,None)
            capture("level-up-second")
            friends_tap(1510,957,50137)
            wait_change("level-up-second",(256,110,930,560))
            capture("level-up-result")
            print("PASS 50137 upgrade, second product and reply")
            print("PASS 50138 refinement")
            print("PASS 50049 separation")
            print("PASS 50078 item and server tag")
            print("PASS 50044 and 50048 composition")

        if game.materials_only:
            materials_journey("ready")
            assert not failed.is_set()
            print("PASS Android crystals, submission, refinement, signet and enhancement")
            return

        def npc_shop_journey():
            game.open_shop.set()
            time.sleep(0.8)
            capture("store")
            friends_tap(500,310,None)
            friends_tap(1185,586,None)
            capture("purchase")
            friends_tap(1130,728,None)
            assert game.bought.wait(5)
            friends_tap(1008,232,None)
            friends_tap(545,380,None)
            capture("sell")
            friends_tap(*tooltip("sell",action=True),None)
            assert game.sold.wait(5)
            capture("buy-back")
            friends_tap(1440,394,None)
            assert game.recovered.wait(5)
            capture("recovered")
            print("PASS 129 sell and 128 buyback")
            friends_tap(1420,231,None)
            print("PASS 50032 shop and 128 quantity")

        if game.shop_only:
            npc_shop_journey()
            assert not failed.is_set()
            wait("ENTER_OK map=1")
            print("PASS Android buy two, sell item 37 and buy it back")
            return

        def welfare_journey():
            friends_tap(1405,175,637)
            capture("welfare-default")
            friends_tap(1250,232,634)
            capture("welfare")
            friends_tap(1430,534,635)
            capture("level-reward")
            if game.welfare_only:
                friends_tap(995,232,553)
                capture("login-streak")
                friends_tap(1430,534,554)
                capture("streak-received")
                friends_tap(795,232,543)
                capture("seven-days")
                friends_tap(948,732,544)
                wait("VISUAL welfare ready 543")
                capture("seven-days-received")
            friends_tap(595,232,541)
            friends_tap(434,557,None)
            capture("daily-prizes")
            friends_tap(1155,394,None)
            friends_tap(948,732,542)
            capture("daily-roll")
            wait("VISUAL welfare ready 541")
            capture("daily-reward")
            friends_tap(395,232,None)
            capture("bonuses")
            friends_tap(590,577,None)
            capture("first-recharge")
            friends_tap(1055,780,638)
            capture("bonus-received")
            friends_tap(1395,232,850)
            capture("monthly")
            friends_tap(395,477,None)
            capture("month-selected")
            friends_tap(1442,729,851)
            capture("month-received")
            friends_tap(1560,232,None)

        if game.welfare_only:
            welfare_journey()
            assert not failed.is_set()
            wait("ENTER_OK map=1")
            assert game.welfare_opens==[637,634,553,543,541,850],game.welfare_opens
            print("PASS Android six welfare tabs and six reward acknowledgements")
            return

        def search_leader():
            bottom_tap("toggle")
            bottom_tap("people")
            time.sleep(0.25)
            adb("shell","input","tap","830","178")
            time.sleep(0.4)
            adb("shell","input","text","Leader")
            time.sleep(0.25)
            if "mInputShown=true" in adb("shell","dumpsys","input_method").decode():
                adb("shell","input","keyevent","4")
                time.sleep(0.4)
            adb("shell","input","tap","1185","178")
            if not found_player.wait(5):
                capture("search-timeout")
                raise AssertionError("No search request after entering Leader")
            time.sleep(0.4)
            adb("shell","input","tap","930","276")
            time.sleep(0.35)

        def open_rank_pages():
            adb("shell","input","tap","1620","76")
            assert rank_pages[0].wait(5)
            time.sleep(0.4)
            capture("rank")
            adb("shell","input","tap","1467","887")
            assert rank_pages[1].wait(5)
            time.sleep(0.4)
            capture("rank-page-two")
            adb("shell","input","tap","1480","180")
            time.sleep(0.25)

        if game.people_only:
            def tap_panel(x,y):
                adb("shell","input","tap",str(x),str(y))
                time.sleep(0.45)
            tap_panel(636,990)
            capture("chat-main")
            # Resolve the item link by its rendered label, independent of font metrics.
            from PIL import Image
            with Image.open(evidence / "region-chat-main.png") as screen:
                first_line = screen.crop((334,250,1450,307)).convert("RGB")
                link = [(x,y) for x in range(first_line.width) for y in range(first_line.height)
                        if first_line.getpixel((x,y)) == (255,170,0)]
            assert len(link) > 12, "Missing item link in local chat"
            x,y = link[len(link)//2]
            tap_panel(334+x,250+y)
            wait_change("chat-main",(210,130,920,900))
            capture("chat-item")
            tap_panel(*tooltip("chat-item"))
            wait_change("chat-item",(210,130,920,900))
            print("PASS Android chat item 37, inspect and return")
            tap_panel(1491,783)
            capture("voice-panel")
            tap_panel(960,592)
            capture("chat-return")
            from PIL import Image, ImageChops, ImageStat
            def panel_diff(left,right):
                rect=(595,380,1325,625)
                with Image.open(evidence / f"region-{left}.png") as a, Image.open(evidence / f"region-{right}.png") as b:
                    return sum(ImageStat.Stat(ImageChops.difference(a.crop(rect).convert("RGB"),b.crop(rect).convert("RGB"))).mean)
            assert panel_diff("chat-main","voice-panel")>5 and panel_diff("chat-main","chat-return")<4
            print("PASS Android open and close voice panel without recording")
            tap_panel(1500,185)
            search_leader()
            tap_panel(608,342)
            assert game.located.wait(5)
            capture("location-report")
            tap_panel(1276,327)
            wait_change("location-report",(530,289,1330,754))
            capture("browse-list")
            tap_panel(1480,180)
            print("PASS Android player location 50066 and return to results")
            bottom_tap("nearby")
            time.sleep(1.2)
            # Scout occupied row one before Leader arrived via 110.
            tap_panel(156,412)
            tap_panel(720,232)
            capture("nearby-actions")
            tap_panel(428,342)
            assert game.equipment.wait(5)
            wait_change("ready",(330,140,1480,920))
            time.sleep(1.4)
            capture("equipment")
            adb("shell","input","tap","1515","276")
            wait_change("equipment",(250,220,1050,800))
            capture("inspected-item")
            adb("shell","input","tap",*map(str,tooltip("inspected-item")))
            time.sleep(0.3)
            tap_panel(1480,180)
            bottom_tap("nearby")
            bottom_tap("toggle")
            open_rank_pages()
            bottom_tap("toggle")
            bottom_tap("friends")
            assert game.contacts[142].wait(5)
            time.sleep(0.6)
            capture("friends-list")
            adb("shell","input","tap","900","300")
            time.sleep(0.4)
            adb("shell","input","tap","1050","351")
            assert detail.wait(5)
            time.sleep(0.4)
            capture("player")
            tap_panel(1480,180)
            tap_panel(1115,185)
            capture("friend-requests")
            tap_panel(1092,891)
            assert game.contacts[143].wait(5)
            tap_panel(1401,891)
            assert game.contacts[145].wait(5)
            capture("requests-done")
            print("PASS Android accept Alpha and reject Beta")
            assert not failed.is_set()
            wait("ENTER_OK map=1")
            print("PASS Android search, equipment, read-only item, ranking, player info")
            return
        adb("shell","input","tap","545","103")
        wait("EFFECT_DETAIL 1401")
        time.sleep(0.35)
        capture("effect")
        adb("shell","input","tap","745","222")
        wait("EFFECT_CLOSED")
        time.sleep(0.25)
        bottom_tap("toggle")
        bottom_tap("bag")
        wait("BAG_OPEN slots=36 visible=2")
        time.sleep(0.4)
        capture("before-change")
        modify_bag.set()
        wait("BAG_OPEN slots=36 visible=1")
        wait("STATUS_COUNT 0", after="STATUS_COUNT 2")
        wait("ITEM_HINT amount=2")
        time.sleep(0.5)
        capture("reward")
        time.sleep(0.4)
        capture("bag")
        adb("shell","input","tap","603","554")
        wait("BAG_SELECTED")
        time.sleep(0.3)
        capture("selection")
        adb("shell","input","tap",*map(str,tooltip("selection")))
        wait_change("selection",(200,120,1720,926))
        if options.items:
            assert not failed.is_set()
            print("PASS Android role, map, bottom menu, bag, item details and dismiss")
            return
        adb("shell","input","tap","648","944")
        assert game.sorted_bag.wait(5)
        time.sleep(0.6)
        capture("sorted")
        adb("shell","input","tap","859","944")
        assert game.contacts[b"9:1:-1:"].wait(5)
        time.sleep(0.6)
        capture("stall-name")
        adb("shell","input","tap","1460","233")
        assert game.contacts[b"9:3:-1:"].wait(5)
        time.sleep(0.5)
        bottom_tap("bag")
        time.sleep(0.6)
        hold = threading.Thread(target=adb,args=("shell","input","swipe","1373","131","1373","131","2000"))
        hold.start()
        time.sleep(0.65)
        capture("pressed")
        hold.join()
        wait_change("pressed",(640,240,1280,710))
        time.sleep(0.3)
        print("PASS bag includes one early addition, updates while open, selects slot 2 and closes")
        bottom_tap("toggle")
        capture("bag-closed")
        adb("shell","input","tap","1680","860")
        assert rejected.wait(4)
        time.sleep(0.5)
        assert b"POSE Female-MeleeWCut" not in adb("logcat", "-d", "-T", since, "--pid=" + pid, "-s", "godot")
        capture("rejected")
        adb("shell","input","tap","1680","860")
        wait("POSE Female-MeleeWCut")
        time.sleep(0.15)
        capture("results")
        print("PASS skill result and grouped damage during attack")
        wait("POSE Female-MeleeWNormalStand",after="POSE Female-MeleeWCut")
        print("PASS server rejects first attack, second cast reaches nearest valid target")
        print("PASS skill icons appeared and cleared on server event")
        with subprocess.Popen(
            ["adb", "-s", DEVICE, "shell", "input", "swipe", "245", "859", "361", "859", "850"]
        ) as gesture:
            time.sleep(0.48)
            capture("gesture")
            assert gesture.wait(timeout=5) == 0
        wait("POSE Female-MeleeWWalk heading=6")
        assert stopped.wait(3), commands
        assert [cmd for cmd, _ in commands] == [107, 413]
        move, stop = [body for cmd, body in commands]
        assert move[1] == stop[1] == 9
        assert (move[2], move[3]) == (5700, 3260)
        assert move[6].split("|")[0] == "5700_3260"
        assert move[6].split("|")[-1] == f"{move[4]}_{move[5]}"
        assert move[2] < stop[2] <= move[4] and 1000000 <= stop[4] < 1030000
        assert stop[6] == 6
        capture("stopped")
        print("PASS Android move and stop")
        warp.set()
        wait("POSE Female-MeleeWRun heading=4")
        capture("north")
        correct.set()
        wait("POSE Female-MeleeWNormalStand heading=0", after="POSE Female-MeleeWRun heading=4")
        time.sleep(1.4)
        capture("corrected")
        assert len(commands) == 2
        print("PASS server changes heading and corrects position without echo")
        relocate.set()
        time.sleep(0.4)
        adb("shell", "input", "tap", "185", "390")
        assert quest_route.wait(4)
        capture("auto-path")
        if options.resident:
            assert game.approached.wait(22)
        assert talk.wait(22)
        time.sleep(0.5)
        capture("conversation")
        adb("shell","input","tap","388","696")
        assert answered.wait(4)
        if options.resident:
            print("PASS marker 4750, displaced NPC 4870, approach 4825 and reply to instance 621")
            return
        time.sleep(0.5)
        capture("dismissed")
        print("PASS NPC dialog opened, selected and closed by the server")
        confirm.set()
        print("PASS tap tracker, route to quest NPC and interact using instance ID")
        wait("ENTER_OK map=1 spawn=(9070.0, 430.0)")
        time.sleep(0.7)
        capture("portal")
        assert accepted.wait(8)
        wait("REGION_ASSETS_READY 10")
        time.sleep(0.45)
        capture("transfer")
        resume.set()
        wait("ENTER_OK map=10 spawn=(1330.0, 2530.0)")
        assert finished.wait(3)
        time.sleep(1)
        capture("arrival")
        print("PASS Android server relocation, portal request, loading, map 10")
        dispatch.set()
        wait("ENTER_OK map=10 spawn=(3510.0, 4070.0)")
        time.sleep(0.8)
        adb("shell","input","tap","185","390")
        assert travel.wait(5)
        wait("ENTER_OK map=5 spawn=(5590.0, 2290.0)")
        assert arrival.wait(6)
        time.sleep(0.5)
        capture("arrived-npc")
        adb("shell","input","tap","185","390")
        delayed.set()
        assert pickup.wait(5)
        print("PASS next quest 102 waits for delayed source NPC 3571, interaction 623")
        print("PASS tap tracker on map 10, transfer via 50038 to group map 5, talk to new instance")
        wait("ENTER_OK map=55 spawn=(2881.0, 2288.0)")
        time.sleep(0.8)
        index = json.loads(Path("out/regions/units.json").read_bytes())
        clip = index["clips"][index["keys"]["1542"]][0]
        assert clip and clip["size"] > 0
        wait(clip["url"])
        time.sleep(0.4)
        capture("herb")
        print("PASS idle clip downloaded for actor 1542 on map 55")
        adb("shell","input","tap","185","390")
        wait("PROGRESS true")
        time.sleep(0.4)
        capture("gathering")
        cancel.set()
        wait("PROGRESS false",after="PROGRESS true")
        print("PASS quest 199 on map 55, collect 780, progress and server cancellation")
        adb("shell","input","tap","960","48")
        wait("PREVIEW_READY 55")
        time.sleep(0.4)
        wait("LOCAL_SPECIALS 3")
        wait("LOCAL_SPECIALS 3",after="LOCAL_SPECIALS 3")
        capture("minimap")
        adb("shell","input","tap","1386","205")
        wait("LOCATION_GROUP npc true")
        time.sleep(0.4)
        capture("locations")
        adb("shell","input","tap","1386","205")
        wait("LOCATION_GROUP npc false")
        adb("shell","input","tap","1542","63")
        wait("WORLD_PAGE -1")
        time.sleep(0.4)
        capture("atlas")
        adb("shell","input","tap","791","178")
        wait("WORLD_PAGE 2")
        time.sleep(0.4)
        capture("area")
        adb("shell","input","tap","414","63")
        wait("CROSS_PAGE 4")
        time.sleep(0.35)
        capture("cross")
        adb("shell","input","tap","688","63")
        wait("TERRITORY_MAP 35")
        time.sleep(0.35)
        adb("shell","input","tap","671","536")
        wait("TERRITORY_DETAIL 90")
        time.sleep(0.35)
        capture("territory")
        adb("shell","input","tap","98","42")
        wait("WORLD_PAGE -1",after="WORLD_PAGE 2")
        adb("shell","input","tap","739","293")
        wait("WORLD_PAGE 2",after="WORLD_PAGE 2")
        adb("shell","input","tap","1542","63")
        time.sleep(0.25)
        print("PASS world screen, both entries to area 2, return to local map")
        adb("shell","input","tap","615","659")
        wait("MAP_ROUTE 55")
        assert map_walk.wait(3)
        capture("destination")
        adb("shell","input","tap","1820","42")
        print("PASS map 55 preview, tap and route 107")
        disconnect.set()
        wait("SESSION_LOST")
        time.sleep(0.35)
        capture("disconnected")
        adb("shell","input","tap","830","595")
        assert resumed.wait(12)
        wait("ENTER_OK map=55 spawn=(3000.0, 2280.0)",after="SESSION_LOST")
        time.sleep(0.5)
        capture("resumed")
        present.set()
        wait_picture()
        time.sleep(0.3)
        adb("shell","input","tap","1057","676")
        time.sleep(0.3)
        capture("challenge")
        adb("shell","input","tap","960","788")
        assert submitted.wait(4)
        time.sleep(0.3)
        capture("submitted")
        defeat.set()
        wait_change("submitted",(570,370,1350,716))
        time.sleep(0.35)
        capture("revival")
        adb("shell","input","tap","960","685")
        assert revived.wait(5)
        wait_change("revival",(570,370,1350,716))
        time.sleep(0.3)
        capture("revived")
        open_prompt.set()
        wait_change("revived",(610,342,1310,710))
        time.sleep(0.35)
        adb("shell","input","tap","1255","598")
        time.sleep(0.3)
        capture("quantity")
        adb("shell","input","tap","790","725")
        assert received.wait(4)
        time.sleep(0.6)
        adb("shell","input","tap","636","990")
        wait_change("quantity",(315,150,520,710))
        time.sleep(0.3)
        capture("chat")
        adb("shell","input","tap","852","882")
        time.sleep(0.4)
        adb("shell","input","text","hello")
        time.sleep(0.25)
        if "mInputShown=true" in adb("shell","dumpsys","input_method").decode():
            adb("shell","input","keyevent","4")
            time.sleep(0.4)
        adb("shell","input","tap","1490","882")
        assert chat_ok.wait(5)
        adb("shell","input","tap","1094","185")
        time.sleep(0.4)
        capture("location-draft")
        adb("shell","input","tap","864","187")
        time.sleep(0.4)
        capture("stickers")
        adb("shell","input","tap","390","292")
        time.sleep(0.25)
        capture("sticker-draft")
        adb("shell","input","tap","1490","185")
        time.sleep(0.4)
        capture("chat-discard")
        adb("shell","input","tap","790","724")
        time.sleep(0.4)
        capture("before-event")
        board.set()
        wait_change("before-event",(55,285,500,605))
        capture("event")
        adb("shell","input","tap","1639","470")
        assert game.chart_ready.wait(5)
        time.sleep(0.5)
        capture("standings")
        adb("shell","input","tap","1490","210")
        time.sleep(0.4)
        print("PASS event standings 50064")
        board_done.set()
        wait_change("event",(55,285,500,605))
        capture("after-event")
        invite.set()
        wait_change("after-event",(611,404,1306,661))
        capture("invitation")
        adb("shell","input","tap","770","621")
        assert joined.wait(4)
        time.sleep(0.5)
        adb("shell","input","tap","397","492")
        time.sleep(.4)
        capture("mini-team")
        adb("shell","input","tap","397","312")
        time.sleep(.4)
        capture("mini-folded")
        adb("shell","input","tap","110","312")
        time.sleep(.4)
        adb("shell","input","tap","397","390")
        time.sleep(.3)
        adb("shell","input","tap","348","214")
        time.sleep(0.5)
        capture("team")
        adb("shell","input","tap","569","173")
        time.sleep(0.4)
        capture("waiting-team")
        game.ask_team.set()
        wait_change("waiting-team",(240,260,1250,455))
        time.sleep(0.5)
        capture("applicant")
        adb("shell","input","tap","818","317")
        assert game.approved.wait(5)
        print("PASS Android applicant 25 shown after 50027 and approved via 50018")
        adb("shell","input","tap","1577","964")
        assert departed.wait(5)
        time.sleep(0.5)
        capture("left-team")
        adb("shell","input","tap","1704","90")
        time.sleep(0.3)
        search_leader()
        capture("search-actions")
        adb("shell","input","tap","1480","180")
        time.sleep(0.25)
        bottom_tap("toggle")
        open_rank_pages()
        adb("shell","input","tap","1405","76")
        time.sleep(0.4)
        capture("agenda")
        adb("shell","input","tap","1300","192")
        time.sleep(0.35)
        capture("sunday")
        from PIL import Image
        for key in ("agenda","sunday"):
            with Image.open(evidence / f"region-{key}.png") as shot:
                # The level column must have text in multiple separate rows.
                for y in (260,356,452):
                    levels = shot.crop((855,y,1072,y+90)).convert("RGB")
                    # A low-level character sees the requirement in red.
                    ink = sum(r > 175 and ((g > 150 and b > 150) or (g < 95 and b < 95))
                              for r,g,b in levels.getdata())
                    assert ink > 100, (key,y)
        print("PASS activity rows rendered on current day and Sunday")
        adb("shell","input","tap","1515","183")
        spawn.set()
        wait(index["clips"][index["keys"]["9"]][0]["url"])
        time.sleep(0.5)
        capture("idle")
        run_unit.set()
        moving = json.loads(Path("out/regions/units-normalrun.json").read_bytes())
        wait(moving["clips"][moving["keys"]["9"]][6]["url"])
        time.sleep(0.9)
        capture("running")
        stop_unit.set()
        wait(index["clips"][index["keys"]["9"]][6]["url"])
        time.sleep(0.3)
        capture("stopped")
        print("PASS creature 490 idle, eastbound move, run and stop")
        voices = json.loads(Path("out/regions/voices.json").read_bytes())
        for kind, action in enumerate(("attack1","attack2")):
            strike[kind].set()
            animation = json.loads(Path(f"out/regions/units-{action}.json").read_bytes())
            wait(animation["clips"][animation["keys"]["9"]][2]["url"])
            if action in voices["actors"]["9"]:
                wait(voices["clips"][voices["actors"]["9"][action]]["url"])
            time.sleep(0.9)
        battle = json.loads(Path("out/regions/units-fightstand.json").read_bytes())
        wait(battle["clips"][battle["keys"]["9"]][2]["url"])
        capture("combat")
        fall.set()
        death = json.loads(Path("out/regions/units-die.json").read_bytes())
        wait(death["clips"][death["keys"]["9"]][2]["url"])
        wait(voices["clips"][voices["actors"]["9"]["die"]]["url"])
        time.sleep(0.55)
        capture("fallen")
        time.sleep(3.1)
        capture("removed")
        return_unit.set()
        time.sleep(0.8)
        capture("returned")
        bottom_tap("toggle")
        bottom_tap("settings")
        time.sleep(0.4)
        capture("settings")
        adb("shell","input","tap","449","559")
        adb("shell","input","tap","1590","157")
        time.sleep(0.3)
        assert not game.display_saved.is_set()
        bottom_tap("settings")
        time.sleep(0.25)
        adb("shell","input","tap","449","559")
        adb("shell","input","tap","1491","901")
        assert game.display_saved.wait(5)
        time.sleep(0.3)
        bottom_tap("settings")
        time.sleep(0.3)
        capture("saved-settings")
        adb("shell","input","tap","1590","157")
        bottom_tap("toggle")
        game.show_area.set()
        wait(index["clips"][index["keys"]["20022"]][0]["url"])
        pieces = json.loads(Path("out/regions/layers-MeleeWNormalStand.json").read_bytes())
        for folder in ("Male/Armor/armor01","Male/Helm/helm11","Male/Weapon/danshoujian01"):
            wait(pieces[folder]["0"]["url"])
        time.sleep(0.6)
        capture("camp")
        game.hide_area.set()
        time.sleep(0.6)
        capture("after-camp")
        game.show_drop.set()
        time.sleep(0.6)
        capture("dropped")
        adb("shell","input","tap","1028","606")
        assert game.taken.wait(5)
        time.sleep(0.4)
        capture("taken")
        for save in (False, True):
            adb("shell","input","tap","1318","1006")
            time.sleep(0.3)
            adb("shell","input","tap","1380","142")
            time.sleep(0.3)
            if not save:
                capture("support")
            adb("shell","input","tap","393","800")
            time.sleep(0.3)
            if save:
                capture("picker")
            adb("shell","input","tap","490","181")
            time.sleep(0.25)
            adb("shell","input","tap","960","142")
            time.sleep(0.2)
            adb("shell","input","tap","615","232")
            time.sleep(0.2)
            if save:
                capture("auto-loot")
                adb("shell","input","tap","534","142")
                time.sleep(0.2)
                capture("training")
            adb("shell","input","tap","1145" if save else "775","920")
            time.sleep(0.3)
            if save:
                assert game.auto_saved.wait(5)
            else:
                assert game.auto_payload is None and not game.auto_saved.is_set()
        assert game.quick_cleared.wait(8)
        capture("on-foot")
        adb("shell","input","swipe","1851","834","1851","834","1300")
        wait_change("on-foot",(580,260,1330,823))
        capture("quick-picker")
        adb("shell","input","tap","1190","471")
        wait_change("quick-picker",(580,260,1330,823))
        print("PASS quick slot delayed reset and long press")
        adb("shell","input","tap","1285","897")
        assert game.mount.wait(5)
        horse = json.loads(Path("out/regions/layers-RideNormalStand.json").read_bytes())
        for _ in range(40):
            log = adb("logcat", "-d", "-T", since, "--pid=" + pid, "-s", "godot").decode()
            assert "SCRIPT ERROR" not in log, log
            matched = [i for i in range(8) if all(
                horse[folder][str(i)]["url"] in log
                for folder in ("Rider/horse01","Male/Armor/armor01","Male/Helm/helm11"))]
            if matched:
                print("PASS matching rider, armor and head", matched)
                break
            time.sleep(0.2)
        else:
            raise AssertionError("Missing matching rider, armor and head")
        time.sleep(0.7)
        capture("mounted")
        adb("shell","input","tap","1285","897")
        assert game.dismount.wait(5)
        time.sleep(0.8)
        capture("dismounted")
        game.poison.set()
        time.sleep(0.5)
        capture("poison")
        game.cured.set()
        time.sleep(0.5)
        capture("cleared")
        from PIL import Image
        def green_count(key):
            with Image.open(evidence / f"region-{key}.png") as picture:
                crop=picture.crop((906,442,1014,600)).convert("RGB")
                return sum(1 for r,g,b in crop.getdata() if g>35 and g>r*3 and g>b*3)
        assert green_count("poison")>green_count("cleared")+80
        print("PASS 45021 local poison tint and immediate removal")
        game.impact.set()
        wait("VISUAL burst=1")
        trace=adb("logcat", "-d", "-T", since, "--pid=" + pid, "-s", "godot").decode()
        if "VISUAL burst=1 low=0 hidden=0" in trace:
            wait(json.loads(Path("out/regions/spells.json").read_text())["1"]["Explode"][0]["url"])
            sounds=json.loads(Path("out/regions/spell-audio.json").read_text())
            wait(sounds["clips"][sounds["actors"]["1"]["Explode"]]["url"])
            print("PASS 45018 downloaded burst")
        else:
            assert "VISUAL burst=1 low=1" in trace or "hidden=1" in trace
            print("PASS 45018 suppressed by frame rate or preferences")
        capture("burst")
        wait("VISUAL flight=1")
        trace=adb("logcat", "-d", "-T", since, "--pid=" + pid, "-s", "godot").decode()
        if "VISUAL flight=1 low=0 hidden=0" in trace:
            wait(json.loads(Path("out/regions/spells.json").read_text())["100"]["Fly"][12]["url"])
            print("PASS 45012 direction 12")
        else:
            assert "VISUAL flight=1 low=1" in trace or "VISUAL flight=1 low=0 hidden=1" in trace
            print("PASS 45012 suppressed by frame rate or preferences")
        capture("flight")
        wait("VISUAL cast=41")
        trace=adb("logcat", "-d", "-T", since, "--pid=" + pid, "-s", "godot").decode()
        if "VISUAL cast=41 low=0 sex=0" in trace:
            wait(json.loads(Path("out/regions/cast-audio.json").read_text())["tw_dhc_m"]["url"])
            print("PASS 45010 male cast cue")
        else:
            assert "VISUAL cast=41 low=1 sex=0" in trace
            print("PASS 45010 low frame rate branch (cast cue not verified)")
        friends_tap(1512,76,None)
        assert game.shell_steps[0].wait(5)
        capture("shells")
        friends_tap(1608,631,None)
        assert game.shell_steps[1].wait(5)
        time.sleep(0.5)
        capture("shell-win")
        friends_tap(1608,787,None)
        assert game.shell_steps[2].wait(5)
        capture("shell-received")
        friends_tap(1753,95,None)
        print("PASS 50072 open, play and receive")
        friends_tap(1512,175,None)
        assert game.blessing[0].wait(5)
        capture("blessing")
        friends_tap(1219,887,None)
        assert game.blessing[1].wait(5)
        time.sleep(12)
        capture("blessed")
        friends_tap(1462,887,None)
        assert game.blessing[2].wait(5)
        capture("claimed")
        friends_tap(1556,142,None)
        print("PASS 50135 open, spin and receive")
        game.show_draw.set()
        time.sleep(0.8)
        capture("draw")
        friends_tap(835,451,None)
        assert game.drawing.wait(5)
        wait("VISUAL draw claim ready")
        capture("award")
        friends_tap(1471,864,None)
        assert game.rewarded.wait(5)
        capture("rewarded")
        friends_tap(1616,136,None)
        print("PASS 50154 draw and receive")
        game.show_rounds.set()
        time.sleep(0.8)
        capture("pool")
        friends_tap(1292,812,None)
        assert game.stages[0].wait(5)
        capture("offer")
        friends_tap(1292,812,None)
        assert game.stages[1].wait(5)
        capture("next-round")
        friends_tap(1592,143,None)
        print("PASS 50095 draw, receive and continue choices")
        mail_journey()
        game.directory.set()
        assert game.contacts[50085].wait(5)
        time.sleep(0.8)
        capture("families")
        friends_tap(1370,830,None)
        assert not game.contacts[50083].is_set()
        capture("join-family")
        friends_tap(790,724,50083)
        friends_tap(530,830,None)
        print("PASS 50085 list and confirmed 50083 request")
        friends_tap(*BOTTOM_TAPS["family"], 50092)
        capture("family-members")
        friends_tap(425,963,None)
        capture("applicants")
        friends_tap(1616,936,None)
        assert not game.contacts[50090].is_set()
        friends_tap(790,724,50090)
        capture("admitted")
        friends_tap(776,936,None)
        capture("family-updated")
        print("PASS 50090 member admission after explicit confirmation")
        friends_tap(1703,89,None)
        print("PASS 50122 membership and 50092 family roster")
        friends_tap(*BOTTOM_TAPS["guild"], 50101)
        capture("guild")
        friends_tap(513,820,50102)
        friends_tap(900,308,None)
        capture("guild-members")
        game.contacts[50101].clear()
        friends_tap(1420,233,50101)
        print("PASS 50102 guild member details")
        friends_tap(421,706,None)
        capture("contribution")
        game.contacts[50101].clear()
        friends_tap(700,660,50101)
        friends_tap(974,820,50105)
        capture("ballot")
        game.contacts[50101].clear()
        friends_tap(1350,234,50101)
        print("PASS 50105 weekly ballot")
        friends_tap(1402,820,50109)
        capture("guild-lands")
        game.contacts[50101].clear()
        friends_tap(1350,234,50101)
        print("PASS 50109 territory list")
        friends_tap(1420,233,None)
        print("PASS 50101 guild details")
        bottom_tap("toggle")
        game.recruit.set()
        time.sleep(0.8)
        capture("ask-guild")
        friends_tap(790,724,50117)
        print("PASS 50116 request and 50117 acceptance")
        welfare_journey()
        skills_journey()
        capture("vendor")
        friends_tap(*BOTTOM_TAPS["nearby"], None)
        capture("nearby")
        friends_tap(156,365,None)
        capture("selected-vendor")
        assert game.browse_once.wait(5)
        friends_tap(1460,233,None)
        capture("peer-face")
        friends_tap(1020,534,None)
        capture("direct-visit")
        assert game.contacts[b"9:7:93:"].wait(5)
        capture("listings")
        friends_tap(1460,233,None)
        game.trade.set()
        time.sleep(0.8)
        capture("trade-invite")
        friends_tap(1130,725,172)
        capture("declined")
        game.reinvite.set()
        time.sleep(0.8)
        friends_tap(790,724,b"9:93:3:7")
        capture("exchange")
        friends_tap(803,620,None)
        capture("exchange-item")
        friends_tap(*tooltip("exchange-item"),None)
        check_food_preview("exchange-item",True)
        print("PASS inspect partner offer before confirmation")
        friends_tap(1170,843,b"9:93:9:7")
        capture("trade-confirmed")
        friends_tap(1500,843,b"9:93:11:7")
        capture("completed-trade")
        print("PASS trade 172 and 173")
        friends_tap(1620,175,50043)
        capture("tokens")
        friends_tap(675,368,None)
        capture("checkout")
        friends_tap(780,508,None)
        wait_change("checkout",(620,405,1300,666))
        capture("coupon-picker")
        friends_tap(1260,445,None)
        wait_change("coupon-picker",(620,405,1300,666))
        friends_tap(1161,695,128)
        friends_tap(835,232,None)
        capture("packs")
        friends_tap(490,319,50200)
        capture("insufficient")
        friends_tap(1130,725,None)
        friends_tap(1512,232,None)
        npc_shop_journey()
        bottom_tap("toggle")
        friends_tap(*BOTTOM_TAPS["friends"], 142)
        capture("contacts")
        friends_tap(1115,185,None)
        capture("invitations")
        friends_tap(1092,891,143)
        friends_tap(1401,891,145)
        friends_tap(1480,185,None)
        friends_tap(425,185,None)
        friends_tap(600,296,None)
        capture("friend-menu")
        friends_tap(1650,950,None)
        capture("friend-dismissed")
        assert not game.contacts[144].is_set()
        friends_tap(600,296,None)
        friends_tap(747,426,144)
        capture("contacts-updated")
        friends_tap(1480,185,None)
        friends_tap(*BOTTOM_TAPS["book"], None)
        capture("book")
        friends_tap(1500,907,None)
        assert game.cancelled.wait(5)
        capture("cancelled")
        friends_tap(1580,157,None)
        bottom_tap("toggle")
        capture("before-duel")
        game.invite_duel.set()
        wait_change("before-duel",(555,280,1365,795))
        capture("duel")
        friends_tap(790,724,None)
        assert game.duel_accepted.wait(5)
        capture("accepted-duel")
        friends_tap(262,120,None)
        capture("pk-options")
        friends_tap(485,345,151)
        capture("pk-selected")
        print("PASS 151 mode selection and 152 server update")
        bottom_tap("toggle")
        friends_tap(108,120,None)
        assert game.profile_open.wait(5)
        capture("profile")
        friends_tap(*ROLE_TAPS["reserve"],None)
        capture("profile-reserve")
        friends_tap(*ROLE_TAPS["reserve"],None)
        friends_tap(*ROLE_TAPS["details"],None)
        capture("role-extra")
        game.profile_open.clear()
        friends_tap(*ROLE_TAPS["info"],None)
        assert game.profile_open.wait(5)
        print("PASS 50001 property list and refresh")
        friends_tap(*ROLE_TAPS["points"],None)
        friends_tap(1290,452,None)
        friends_tap(1290,668,None)
        friends_tap(1260,814,None)
        capture("points-confirm")
        friends_tap(790,724,516)
        capture("points-applied")
        friends_tap(646,814,None)
        print("PASS 516 nonzero deltas and 50001 refresh")
        friends_tap(*ROLE_TAPS["change"],None)
        assert game.swapped.wait(5)
        friends_tap(*ROLE_TAPS["face"],None)
        capture("faces")
        friends_tap(960,559,None)
        assert game.face_selected.wait(5)
        capture("chosen")
        game.confirm_face.set()
        wait_change("chosen",(326,164,412,250))
        capture("confirmed")
        friends_tap(*ROLE_TAPS["titles"],None)
        friends_tap(*ROLE_TAPS["second-title"],None)
        capture("titles")
        friends_tap(*ROLE_TAPS["set-title"],None)
        assert game.title_set.wait(5)
        capture("active-title")
        friends_tap(*ROLE_TAPS["standing"],None)
        capture("standing")
        friends_tap(*ROLE_TAPS["close"],None)
        capture("before-crafting")
        friends_tap(*BOTTOM_TAPS["crafting"], None)
        wait_change("before-crafting",(290,160,1600,910))
        capture("crafting")
        friends_tap(1565,178,None)
        wait_change("crafting",(290,160,1600,910))
        bottom_tap("toggle")
        capture("before-gems")
        game.open_store.set()
        wait_change("before-gems",(360,180,1500,880))
        capture("warehouse")
        friends_tap(1221,150,None)
        friends_tap(790,724,762)
        friends_tap(1416,150,244)
        capture("warehouse-sorted")
        friends_tap(1611,150,None)
        print("PASS 206 warehouse, 762 withdrawal, 764 balance, 244 sorting")
        materials_journey("before-gems")
        print("PASS 50001 profile, 50055 selection and confirmed change")
        print("PASS duel invitation and 50035 response")
        print("PASS quest details and 156 cancellation")
        print("PASS list, accept, reject and remove friend")
        print("PASS ride state 50046 and horse resource")
        print("PASS automation settings close, reopen, save and decode 50015")
        print("PASS 147 ground item, touch, 150 pickup and authoritative removal 148")
        print("PASS settings cancel, save, reopen and 50014")
        assert game.saved.is_set() and game.consumed.is_set()
        assert game.probes>=2 and {1,55}.issubset(game.locations)
        print("PASS heartbeat intervals and positions on two maps")
        print("PASS monster death clip, removal interval and return sequence")
        print("PASS creature 490 normal and special attack, return to fight stance")
        print("PASS paging ranks 1 and 2")
        print("PASS team 4 invitation, join and leave")
        print("PASS event board display and return to tasks")
        print("PASS system and private messages, nearby reply 159")
        print("PASS 50060 server prompt, increment and confirmed quantity")
        print("PASS 50010 choice, 50011 reply and player revival 119")
        print("PASS synthetic choice, confirmation and single 50153 reply")
        print("PASS resume on selected server using 100, 104, 105, 106 without a second roster")
        assert pid == adb("shell", "pidof", PKG).decode().strip()
        assert not failed.is_set(), "game thread failed"
        print("PASS Android synthetic role enters map 1")


if __name__ == "__main__":
    run()
