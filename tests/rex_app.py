"""Two disposable Rex app clients. Print every dispatch, including unexpected ones."""

import asyncio
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lua/nv/rex"))
from control import Control


class App(Control):
    def __init__(self, label):
        self.label = label

    async def connect(self, path, instance, session=None):
        client_id = await super().connect(path, {"kind": "app", "label": self.label})
        status = await self.request("server.status")
        assert status["instance_id"] == instance
        if session:
            await self.request("session.attach", session_id=session)
        schema = {"type": "object", "properties": {"n": {"type": "integer"}}, "required": ["n"]}
        actions = [{"name": "test." + name, "args": schema} for name in ("ok", "refuse", "timeout", "drop")]
        await self.request("client.keymap", actions=actions, server_actions="none")
        return client_id

    async def request(self, method, **payload):
        message = await super().request(method, **payload)
        assert "error" not in message, message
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
            reply = {"result": {"ok": True, "items": [1, None, 3], "empty": [], "absent": None, "obj": {}}}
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
