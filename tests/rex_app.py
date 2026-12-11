"""Two disposable Rex app clients. Print every dispatch, including unexpected ones."""

import asyncio
import base64
import json
import os
import sys


class App:
    def __init__(self, label):
        self.label = label

    async def connect(self, path, instance, session=None):
        self.reader, self.writer = await asyncio.open_unix_connection(path)
        key = base64.b64encode(os.urandom(16)).decode()
        self.writer.write((
            "GET /api/control HTTP/1.1\r\nHost: rex\r\nConnection: Upgrade\r\n"
            "Upgrade: websocket\r\nSec-WebSocket-Protocol: rex.control.v1\r\n"
            f"Sec-WebSocket-Version: 13\r\nSec-WebSocket-Key: {key}\r\n\r\n"
        ).encode())
        headers = await self.reader.readuntil(b"\r\n\r\n")
        assert headers.startswith(b"HTTP/1.1 101 ")
        self.send(type="hello", api_revision=31, client={"kind": "app", "label": self.label})
        hello = await self.receive()
        assert hello["api_revision"] == 31
        status = await self.request("server.status")
        assert status["instance_id"] == instance
        if session:
            await self.request("session.attach", session_id=session)
        schema = {"type": "object", "properties": {"n": {"type": "integer"}}, "required": ["n"]}
        actions = [{"name": "test." + name, "args": schema} for name in ("ok", "refuse", "timeout", "drop")]
        await self.request("client.keymap", actions=actions, server_actions="none")
        return hello["client"]["id"]

    def send(self, **message):
        data = json.dumps(message).encode()
        size = len(data)
        length = bytes([128 + size]) if size < 126 else b"\xfe" + size.to_bytes(2, "big")
        key = os.urandom(4)
        self.writer.write(b"\x81" + length + key + bytes(b ^ key[i % 4] for i, b in enumerate(data)))

    async def receive(self):
        # The fixture exchanges only small, unfragmented text frames.
        opcode, size = await self.reader.readexactly(2)
        assert opcode == 0x81 and size <= 126
        if size == 126:
            size = int.from_bytes(await self.reader.readexactly(2), "big")
        return json.loads(await self.reader.readexactly(size))

    async def request(self, method, **payload):
        self.send(type="request", id=method, method=method, payload=payload)
        while True:
            message = await self.receive()
            if message["type"] == "response":
                assert message["id"] == method and "error" not in message, message
                return message["payload"]

    async def serve(self):
        while True:
            message = await self.receive()
            if message["type"] != "event" or message["payload"]["type"] != "client_perform_requested":
                continue
            call = message["payload"]["payload"]
            action = call["action"]
            print(self.label, action, flush=True)
            if action == "test.drop":
                self.writer.close()
                return
            if action == "test.timeout":
                continue
            if action == "test.ok":
                assert call["args"]["nested"] == [{}, False]
                await asyncio.sleep(call["args"]["n"] / 1000)
            reply = {"result": {"ok": True}}
            if action == "test.refuse":
                reply = {"error": {"code": "refused", "message": "private fixture diagnostic"}}
            self.send(type="request", id=call["call_id"], method="client.reply",
                      payload={"call_id": call["call_id"], **reply})


async def main(path, instance, session):
    chosen, decoy = App("chosen"), App("decoy")
    selected = await chosen.connect(path, instance, session)
    other = await decoy.connect(path, instance)
    print("ready", selected, other, flush=True)
    await asyncio.gather(chosen.serve(), decoy.serve())


asyncio.run(main(*sys.argv[1:]))
