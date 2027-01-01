#!/usr/bin/env python3
"""Hook Claude Code: krátku správu uloží ako ukážku pre okno KAI Mayday. Nič neposiela na internet, Claude nikdy nezastaví.
Priečinok KAI Mayday sa zadáva premennou KAI_MAYDAY_DIR; bez nej sa nestane nič."""
import json, os, re, sys, time
from pathlib import Path


def sprava(d):
    kde = Path(d.get("cwd") or ".").name
    if d.get("hook_event_name") == "Notification": return f"Claude čaká na teba: {kde}", d.get("message") or ""
    if d.get("stop_hook_active"): return None
    return f"Hotovo: {kde}", d.get("last_assistant_message") or ""


def main():
    k = os.environ.get("KAI_MAYDAY_DIR")
    if not k or not Path(k).is_dir(): return
    s = sprava(json.load(sys.stdin))
    if not s: return
    t = " ".join(re.sub(r"[*`#>|]", "", s[1]).split()); t = t if len(t) <= 280 else t[:279].rsplit(" ", 1)[0] + "…"
    u = Path(k) / "ukaz"; u.mkdir(exist_ok=True)
    c = u / f"{time.strftime('%Y%m%d_%H%M%S')}_{os.getpid()}.json"; d = c.with_suffix(".tmp")
    d.write_text(json.dumps({"nadpis": s[0], "text": t, "subory": []}, ensure_ascii=False), "utf-8"); os.replace(d, c)


if __name__ == "__main__":
    try: main()
    except Exception as e: print(f"KAI Mayday: {e}", file=sys.stderr)
