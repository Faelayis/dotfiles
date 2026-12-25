from kittens.tui.handler import result_handler
from kitty.clipboard import set_clipboard_string


def main(args: list[str]) -> str:
    return ''


@result_handler(no_ui=True)
def handle_result(args: list[str], answer: str, target_window_id: int, boss) -> None:
    window = boss.window_id_map.get(target_window_id)
    if window is None:
        return
    text = window.text_for_selection()
    if text:
        set_clipboard_string(text)
    else:
        window.write_to_child('\x1b[67;6u')
