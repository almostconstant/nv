# Review text exchanged with a Rex terminal

Use Neovim 0.13+ with [nv.rex](rex.md), Mini Pick and a running local Rex
server. Choose a terminal whose program you trust and control. The picker
can include the terminal running your editor.

From the checkout, load [the example](../contrib/rex-text.lua) and choose a
terminal with Enter. This gives it the process-local name `review`.

```vim
:lua RexText = dofile("contrib/rex-text.lua")
:lua RexText.choose("review")
```

Make a Visual selection and press Escape to finish it. Run the next action
and review the exact session and block IDs before confirming the paste.

```vim
:lua RexText.paste("review")
```

Each action starts a separate `vim.async` task. Paste reads the target and
selection before yielding. Changing the binding or editing later cannot
redirect that request or change its text. Empty text and ASCII controls
except tab and LF are refused. The example requires an explicit
`bracketed_paste` flag set to boolean `true`. With it off, Rex 1.0.1 can turn
LF into Return. Even after checking, the mode or receiving program can
change. Acknowledgement cannot tell you what the program did. If delivery
is uncertain or the task was cancelled, check the receiver before considering
another paste.

To inspect the screen and available scrollback, run a separate read.

```vim
:lua RexText.snapshot("review", 65536)
```

The new scratch split contains only plain text. The window bar shows
`truncated` separately. The byte limit keeps a UTF-8 prefix, so recent
output can be missing. A snapshot cannot identify a command's result.
Nothing is forwarded automatically. To send part back, select just that
part in the split, press Escape, then explicitly run the paste action again.
Close the split to discard the snapshot.
