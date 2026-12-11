"""One local Rex control connection for JSON that Rex Lua cannot round-trip."""

import asyncio
import base64
import hashlib
import json
import os
import sys
from urllib.parse import unquote, urlsplit


class Control:
    async def connect(self, path, client):
        self.reader, self.writer = await asyncio.open_unix_connection(path)
        key = base64.b64encode(os.urandom(16)).decode()
        self.writer.write((
            "GET /api/control HTTP/1.1\r\nHost: rex\r\nConnection: Upgrade\r\n"
            "Upgrade: websocket\r\nSec-WebSocket-Protocol: rex.control.v1\r\n"
            f"Sec-WebSocket-Version: 13\r\nSec-WebSocket-Key: {key}\r\n\r\n"
        ).encode())
        headers = (await self.reader.readuntil(b"\r\n\r\n")).split(b"\r\n")
        accept = hashlib.sha1((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest()
        fields = {k.lower(): v.strip() for k, v in (line.split(b":", 1) for line in headers[1:-2])}
        if (not headers[0].startswith(b"HTTP/1.1 101 ")
                or fields.get(b"sec-websocket-accept") != base64.b64encode(accept)
                or fields.get(b"sec-websocket-protocol") != b"rex.control.v1"):
            raise ValueError("Invalid Rex handshake")
        self.send(type="hello", api_revision=31, client=client)
        hello = await self.receive()
        if hello.get("api_revision") != 31:
            raise ValueError("Unsupported API revision")
        return hello["client"]["id"]

    def frame(self, opcode, data):
        size = len(data)
        if size < 126:
            length = bytes([128 + size])
        elif size < 65536:
            length = b"\xfe" + size.to_bytes(2, "big")
        else:
            length = b"\xff" + size.to_bytes(8, "big")
        key = os.urandom(4)
        self.writer.write(bytes([128 + opcode]) + length + key + bytes(b ^ key[i % 4] for i, b in enumerate(data)))

    def send(self, **message):
        self.frame(1, json.dumps(message, allow_nan=False).encode())

    async def receive(self):
        data = bytearray()
        opcode = 1
        while True:
            flags, size = await self.reader.readexactly(2)
            if flags & 0x70 or size > 127:
                raise ValueError("Invalid frame")
            if size >= 126:
                size = int.from_bytes(await self.reader.readexactly(2 if size == 126 else 8), "big")
            if len(data) + size > 16 * 1024 * 1024:
                raise ValueError("Oversized response")
            if flags == 0x89 and size <= 125:
                self.frame(10, await self.reader.readexactly(size))
                continue
            if flags & 15 == 8:
                raise ConnectionError()
            if flags & 15 != opcode:
                raise ValueError("Unexpected frame")
            data.extend(await self.reader.readexactly(size))
            if flags & 128:
                return json.loads(data)
            opcode = 0

    async def request(self, method, **payload):
        self.send(type="request", id=method, method=method, payload=payload)
        while True:
            message = await self.receive()
            if message["type"] == "response":
                if message["id"] != method:
                    raise ValueError("Unexpected response")
                return message


async def call(endpoint, instance, method, params):
    client = Control()
    sent = False
    try:
        if not endpoint.startswith("unix:///"):
            return {"error": "client_unavailable"}
        path = unquote(urlsplit(endpoint).path)
        await asyncio.wait_for(client.connect(path, {"kind": "cli"}), 10)
        status = await asyncio.wait_for(client.request("server.status"), 10)
        if status["payload"]["instance_id"] != instance:
            return {"error": "stale_target"}
        sent = True
        # A full client queue can take 16 * 30s before our reply deadline starts.
        reply = await asyncio.wait_for(client.request(method, **params), 600 if method == "client.perform" else 10)
        if "error" in reply:
            return {"error": reply["error"]["code"], "sent": True}
        return {"value": reply["payload"]}
    except (OSError, EOFError, asyncio.TimeoutError):
        return {"error": "disconnected", "sent": sent}
    except (KeyError, ValueError, TypeError):
        return {"error": "protocol", "sent": sent}


if __name__ == "__main__":
    print(json.dumps(asyncio.run(call(**json.load(sys.stdin)))))
