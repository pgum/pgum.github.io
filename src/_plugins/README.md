# Jekyll plugins

Run `make tests-plugins` from the repository root to test the custom tags
and filters. Run `make check` to check the built site as well.

## Include a Liquid template

`include_absolute` resolves paths relative to `src/`. It renders Liquid in
the file and makes parameters available through `include`, just like
Jekyll’s `include` tag.

```liquid
{% include_absolute 'other/folder/message.html' name='reader' %}
```

The original `include_absolute` tag is MIT licensed.

## Show source code, commands and output

Snippet tags read files literally, preserving expressions like
`{{ inventory_hostname }}`. Paths and extensions come from `code` in
`src/_config.yml`. With the current configuration, `code` shows all three
blocks, `shell` shows the command and output, and `output` shows the log alone.

| Block | File for a snippet named `example` | Skip option |
| --- | --- | --- |
| Source | `src/code/example` | `nosource=true` |
| Command | `src/code/shells/example.cmd` | `noshell=true` |
| Output | `src/code/logs/example.log` | `noout=true` |

```liquid
{% code devops/mycluster/inventory.ini lang=ini noshell=true noout=true %}
{% code devops/create_vms.ps1 lang="powershell" cfrom=88 cto=91 noshell=true noout=true %}
{% shell devops/ansible/user olines="42,51" %}
{% output devops/ansible/ping ofrom=19 oto=24 %}
```

- Use `cfrom`, `cto` and `clines` for source, `sfrom`, `sto` and `slines` for
  commands, and `ofrom`, `oto` and `olines` for output.
- Lines start at 1. Ranges include both ends. An omitted bound defaults to
  the first or last line. Lists always refer to the original file.
  For example, `cfrom=2 cto=5 clines="1,3,5"` displays lines 3 and 5.
  Invalid numbers, reversed ranges and empty selections fail the build.
- `lang` sets highlighting for source and commands. Quote a language name
  if it could also be a Liquid variable. Output stays plain text.
- `title="Example %s"` substitutes the filename for `%s`. Use `nolines=true`
  to hide line numbers, `nolink=true` to hide the source link or
  `noheader=true` to hide the source header.

## Slide sections

A top-level horizontal rule starts a new slide. A standalone plain-text
paragraph containing `Note:` starts speaker notes until the next slide.
Use inline code to display the marker literally.
