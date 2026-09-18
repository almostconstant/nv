# Markdown reading showcase

Use this file to compare **Markview**, raw Markdown, **Snacks Image**, and the
**browser preview**. Rendering differences are expected; this is a visual test,
not a promise that every renderer supports every extension.

| Action | Key |
| :--- | :--- |
| Toggle Markview rendering | `\r` |
| Toggle 80-column Zen view | `\z` |
| Open browser preview | `\p` |
| Stop browser preview | `\P` |
| Open link under cursor | `gx` |
| Toggle line wrapping | `\w` |
| Toggle checkbox on current line | `\x` |

For local source files, try native `gf` with the cursor on the path. `gx` uses
an external opener; relative paths and anchors may behave differently from
browser navigation. Some links below deliberately probe those differences.

## 1. Headings

### Heading level 3

#### Heading level 4

##### Heading level 5

###### Heading level 6

Setext heading level 2
----------------------

## 2. Inline formatting

Plain text, **bold**, *italic*, ***bold italic***, __alternate bold__,
_alternate italic_, ~~strikethrough~~, and `inline code`.

Escaped syntax: \*not italic\*, \[not a link\], \# not a heading.

Code containing a backtick: `` `quoted` ``. Code containing pipes: `a | b`.

Unicode: æ ø å — café — 日本語 — λ → ∞. Emoji: 🌱 🐈 ✅.

This is a long paragraph intended to soft-wrap at the normal window edge without inserting actual newlines. Use `\r` to compare Markview rendering with native source display, concealed link destinations, **bold phrases**, and inline code such as `vim.opt_local.wrap = true` while moving the cursor through the paragraph.

This sentence has a soft
line break in its source.

This sentence has a hard break using a trailing backslash.\
This should appear on the next line.

---

## 3. Lists and tasks

- First item
- Second item with **emphasis**
  - Nested item
  - Another nested item
    - Third level
- Final item

1. First step
2. Second step
   1. Nested ordered step
   2. Another nested step
3. Third step

- [ ] Unchecked task
- [x] Completed task
- [ ] Parent task
  - [x] Nested completed task
  - [ ] Nested pending task

## 4. Quotes and callouts

> Ordinary block quote, with **bold text** and a [link to Neovim](https://neovim.io/).
>
> Second paragraph inside the quote.
>
> > Nested quote.

GitHub-style alerts below are extensions; styling may differ by renderer.

> [!NOTE]
> Useful context, not an error.

> [!TIP]
> Use `\r` to compare rendered and source views.

> [!IMPORTANT]
> Local image should work without network access.

> [!WARNING]
> Remote images contact external servers when fetched.

> [!CAUTION]
> Browser previews should be used with trusted documents.

## 5. Tables

### Alignment and inline formatting

| Left aligned | Centered | Right aligned |
| :--- | :---: | ---: |
| Plain text | yes | 1 |
| **Bold text** | *italic* | 12 |
| `inline code` | ~~removed~~ | 123 |
| [Neovim](https://neovim.io/) | ✅ | 1,234 |
| Escaped pipe: a \| b | æøå | -5.25 |
| Empty cell follows | | 0 |

### Deliberately uneven source widths

| Item | Description | Count |
| --- | --- | ---: |
| A | Short | 1 |
| Longer item name | A description with more words | 200 |
| C | **Styled** and `coded` | 3 |

### Wide table

Narrow terminal windows may wrap or clip this table. Compare browser preview.

| Component | Purpose | Example path or command | Notes |
| :--- | :--- | :--- | :--- |
| Markview | Render headings, lists, links, and tables | `after/ftplugin/markdown.lua` | Text remains editable while presentation changes |
| Snacks Image | Show actual images using Kitty graphics | `docs/assets/markdown-shapes.png` | Scrolling and resizing should keep image placement sensible |
| Browser preview | Render complete documents and Mermaid diagrams | `:LivePreview start` | Browser is the fallback for large diagrams and wide tables |

## 6. Code blocks

```lua
local message = "Hello, Markdown"
vim.notify(message)
```

```sh
# Display text only; this document does not execute commands.
printf '%s\n' 'Hello from a fenced shell block'
```

```json
{
  "enabled": true,
  "items": ["tables", "images", "links"]
}
```

```
Unspecified language: plain code block.
    Indentation should survive.
```

    Indented code block without fences.
    Second line of the block.

## 7. External links

- [Neovim homepage](https://neovim.io/)
- [Kitty graphics protocol](https://sw.kovidgoyal.net/kitty/graphics-protocol/)
- [Link with a title](https://neovim.io/doc/ "Neovim documentation")
- [Reference-style link][neovim-docs]
- Autolink: <https://neovim.io/>
- Bare URL, extension-dependent: https://neovim.io/
- URL with query and fragment: [Lua manual](https://www.lua.org/manual/5.1/manual.html?source=nv#2.1)

Try `gx` both on the link label and on the destination in raw view. Reference
links are a separate test; do not assume identical support to inline links.

[neovim-docs]: https://neovim.io/doc/ "Reference-style destination"

## 8. Relative file references and anchors

- [Sibling Markdown file](configuration.md)
- [Repository README, one directory up](../README.md)
- [README setup section](../README.md#setup)
- [Local PNG file](assets/markdown-shapes.png)
- [Lua source file](../init.lua)
- [Jump to images in this document](#9-images)
- [Jump to the explicit anchor below](#explicit-target)

Raw path for `gf`: `configuration.md`.

Paths outside this document's directory, such as `../README.md`, may not be
served by the browser preview's document-root setting. This is an intentional
boundary test, not necessarily a rendering failure.

<a id="explicit-target"></a>

**Explicit anchor target.** Browser and terminal navigation may differ.

## 9. Images

### Local PNG: offline baseline

Expected image: blue rounded rectangle, green circle, yellow triangle on a dark
background. Source image is 640 × 200 pixels.

![Blue rectangle, green circle, and yellow triangle](assets/markdown-shapes.png)

Text immediately after image. Check placement while scrolling, resizing, and
switching between raw and rendered views.

### Same image using reference syntax

![Reference-style local image][local-shapes]

[local-shapes]: assets/markdown-shapes.png "Three colored shapes"

### Clickable image

[![Click these shapes to visit Kitty documentation](assets/markdown-shapes.png)](https://sw.kovidgoyal.net/kitty/)

### Remote image: requires network

This requests an image from GitHub's infrastructure. A failed download should
not prevent reading the rest of the document.

![Neovim logo from its upstream repository](https://raw.githubusercontent.com/neovim/neovim/master/runtime/nvim.png)

## 10. Mermaid diagrams

Use `\p` for rendered diagrams. Terminal view may retain fenced source;
Mermaid CLI is intentionally not included in nv.

```mermaid
flowchart LR
    A[Open Markdown] --> B{Need richer view?}
    B -->|Text and tables| C[Markview]
    B -->|Images| D[Snacks Image]
    B -->|Diagrams or wide tables| E[Browser preview]
```

```mermaid
sequenceDiagram
    participant Reader
    participant Neovim
    participant Browser
    Reader->>Neovim: Open this document
    Reader->>Neovim: Press local leader + p
    Neovim->>Browser: Open local preview
    Browser-->>Reader: Render Markdown and Mermaid
```

## 11. Renderer-dependent extras

These are compatibility probes, not required features of every view.

### Footnote

A sentence with a footnote.[^sample]

[^sample]: Footnote text with **formatting** and a [link](https://neovim.io/).

### HTML details

<details>
<summary>Expand this section in the browser</summary>

Hidden paragraph with **bold text** and `inline code`.

</details>

### HTML elements and comment

Keyboard hint: <kbd>Ctrl</kbd> + <kbd>C</kbd>.

Subscript: H<sub>2</sub>O. Superscript: x<sup>2</sup>.

<!-- This comment should be visible in source; rendered views may hide it. -->

### Math

Inline: $E = mc^2$.

$$
\sum_{i=1}^{n} i = \frac{n(n+1)}{2}
$$

Browser preview supports math. Snacks math conversion is disabled in nv.

## 12. Visual check list

- [ ] Headings and inline styles remain readable, without heading backgrounds or gutter signs.
- [ ] Setext underlines and horizontal rules stay source-sized instead of spanning the window.
- [ ] Bullets use `·`; checkboxes use muted `☐` and lavender `☑`; `\x` toggles this task.
- [ ] Markdown soft-wraps at the normal window edge.
- [ ] `\z` opens a centered 80-column view with no visible duplicate behind it.
- [ ] Code backgrounds remain readable while wrapping.
- [ ] `\r` toggles Markview without changing layout or image handling.
- [ ] Resizing, changing files, opening splits, and repeated toggles behave normally.
- [ ] Tables align; wide-table limitations are understandable.
- [ ] Long paragraphs remain single source lines; toggling never changes file contents.
- [ ] Local images render in Kitty and stay placed while scrolling.
- [ ] Images still behave after resizing or opening a split.
- [ ] `gx` opens ordinary external links.
- [ ] Relative links, references, and anchors have been checked separately.
- [ ] `\p` opens browser preview with images and Mermaid diagrams.
- [ ] Browser updates after editing text.
- [ ] `\P` stops browser preview server.
