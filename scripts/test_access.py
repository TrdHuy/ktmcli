"""Loopback only. The driver receives an ephemeral port from this test."""
import os
import subprocess
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from urllib.parse import parse_qs


class SDK(BaseHTTPRequestHandler):
    def do_POST(self):
        body=self.rfile.read(int(self.headers["Content-Length"]))
        self.server.requests.append((self.path,parse_qs(body.decode())))
        response=[b"\x12\x02OK",b"\x08\xc8\x01\x1a\x03tmp\x20\x3c",b"\x08\xc8\x01",b"\x08\xc8\x01"][len(self.server.requests)-1]
        self.send_response(200)
        self.send_header("Content-Length", str(len(response)))
        self.end_headers()
        self.wfile.write(response)


def main():
    with HTTPServer(("127.0.0.1",0),SDK) as server:
        server.requests=[]
        thread=threading.Thread(target=server.serve_forever,daemon=True)
        thread.start()
        try:
            script=Path(__file__).with_name("account_roundtrip.gd").resolve()
            result=subprocess.run([os.environ["G"],"--headless","--path","client","--script",script,
                                   "--",str(server.server_port)],timeout=15,capture_output=True,text=True,check=True)
        finally:
            server.shutdown()
            thread.join()
    assert "PASS account HTTP round trip" in result.stdout and not result.stderr, result.stderr
    common={"UserName":["sample01"]}
    address={"Email":["qa+form@example.org"]}
    change="/ChangePasswordSDK.aspx"
    assert server.requests==[
        ("/RegisterSDK.aspx",{**common,**address,"PhoneNumber":["+123456789"],"Password":["test & only"]}),
        (change,{**common,**address,"Step":["1"]}),
        (change,{**common,**address,"Step":["2"],"Token":["tmp"],"Answer":["123456"]}),
        (change,{**common,"Step":["3"],"Token":["tmp"],"Pass":["test & only"]}),
    ]
    print("PASS registration, three recovery steps and invalidation")


if __name__=="__main__":
    main()
