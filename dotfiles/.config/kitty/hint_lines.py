# Prefix+Shift+F (workflow.conf): pick lines by label, copy them one per line. Hints' own
# --type line --multiple joins them with \n\r, which pastes a stray character between lines.
import re


def mark(text, args, Mark, extra_cli_args, *a):
    # A wrapped line is one match: its rows end in \r, only the real end is \n; \0 is padding.
    for idx, m in enumerate(re.finditer(r'[^\n]*[^\s\0]', text)):
        yield Mark(idx, *m.span(), re.sub(r'[\r\0]', '', m[0]), {})


def handle_result(args, data, target_window_id, boss, extra_cli_args, *a):
    from kitty.clipboard import set_clipboard_string

    # rstrip: hints adds a space after each pick in --multiple mode
    lines = [line.rstrip() for line in data['match'] if line]
    if lines:
        set_clipboard_string('\n'.join(lines))
