"""Respond once to a bracketed paste, recording every byte from the PTY."""
import os
import tty

tty.setraw(0)
with open("example-input", "wb", buffering=0) as log:
    os.write(1, b"\x1b[?2004h")
    data = b""
    count = 0
    while chunk := os.read(0, 4096):
        log.write(chunk)
        data += chunk
        if data.count(b"\x1b[201~") > count:
            count += 1
            if count == 1:
                os.write(1, b"reply: cherry\r\nkeep this private")
            else:
                os.write(1, b"\x1b[?2004l")
