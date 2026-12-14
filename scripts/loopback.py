"""Serve one synthetic session on the local machine."""
import json
import socket
import struct

with socket.create_server(("127.0.0.1", 28761)) as listener:
    # The macOS runner can take over 12 seconds to initialize the editor.
    listener.settimeout(120)
    print("LISTENING", flush=True)
    peer, _ = listener.accept()
    with peer, peer.makefile("rb") as stream:
        peer.settimeout(5)
        for operation in ("hello", "roster", "enter"):
            length, = struct.unpack("<I", stream.read(4))
            if not 2 <= length <= 65536 or json.loads(stream.read(length)) != {"op": operation}:
                raise ValueError("Unexpected request")
            answer = json.dumps({"ack": operation, "ok": True}).encode()
            peer.sendall(struct.pack("<I", len(answer)) + answer)
