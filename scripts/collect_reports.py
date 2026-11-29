#!/usr/bin/env python3
"""Сводка отчётов doctor.py по группе (для преподавателя).

Студенты сдают блок «BEGIN RL-COURSE DOCTOR REPORT … END» (или файл
runs/doctor/doctor-*.json). Сложите присланное в одну папку — по файлу на
студента, имя файла = имя студента (подойдут .txt, .json, .md, .eml) — и запустите:

    python scripts/collect_reports.py reports/              # таблица в консоль (Markdown)
    python scripts/collect_reports.py reports/ --csv out.csv

Только стандартная библиотека.
"""
from __future__ import annotations

import argparse
import csv
import json
import re
import sys
from collections import Counter
from pathlib import Path

BEGIN = "----- BEGIN RL-COURSE DOCTOR REPORT -----"
END = "----- END RL-COURSE DOCTOR REPORT -----"
STATUS = {"ok": "OK", "warn": "!", "fail": "XX", "na": "—"}


def extract(text: str) -> dict | None:
    """JSON отчёта из текста: между маркерами или весь файл целиком."""
    m = re.search(re.escape(BEGIN) + r"\s*(.+?)\s*" + re.escape(END), text, re.S)
    raw = m.group(1) if m else text.strip()
    raw = re.sub(r"\s*\n\s*", " ", raw)  # почтовые клиенты переносят длинные строки
    try:
        data = json.loads(raw)
    except ValueError:
        return None
    return data if isinstance(data, dict) and "verdict" in data else None


def where(sysf: dict) -> str:
    parts = []
    if sysf.get("cloud"):
        parts.append(sysf["cloud"])
    if sysf.get("container"):
        parts.append("Docker")
    if sysf.get("wsl"):
        parts.append("WSL2")
    if sysf.get("virtualization") and not sysf.get("wsl"):
        parts.append("ВМ " + str(sysf["virtualization"]))
    return ", ".join(parts) or "нативно"


def row(name: str, rep: dict) -> dict:
    sysf, py, verdict = rep.get("system", {}), rep.get("python", {}), rep.get("verdict", {})
    problems = [f"{i['key']}" for i in rep.get("items", [])
                if i.get("status") == "fail" and i.get("section") != "ИТОГ"]
    if sysf.get("avx") is None:
        avx = "ARM" if sysf.get("arch") in ("arm64", "aarch64") else "?"
    else:
        avx = "да" if sysf.get("avx") else "НЕТ"
    return {
        "студент": name,
        "ОС": f"{sysf.get('os', '?')} {sysf.get('arch', '')}".strip(),
        "где": where(sysf),
        "Python": py.get("python", "?"),
        "AVX": avx,
        "x86": sysf.get("x86_level") or "",
        "v0 готов": "да" if verdict.get("v0_ready") else "НЕТ",
        "прогноз v1": STATUS.get(verdict.get("v1_forecast", ""), "?"),
        "GPU": "да" if verdict.get("gpu") else "",
        "версии не из lock": ", ".join(py.get("version_mismatch", [])),
        "красные пункты": ", ".join(problems),
        "doctor": rep.get("doctor_version", "?"),
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Сводка отчётов doctor.py по группе")
    ap.add_argument("folder", type=Path, help="папка с присланными отчётами")
    ap.add_argument("--csv", type=Path, help="сохранить таблицу в CSV (для Excel)")
    args = ap.parse_args()

    rows, bad = [], []
    for path in sorted(p for p in args.folder.iterdir() if p.is_file()):
        rep = extract(path.read_text(encoding="utf-8", errors="replace"))
        if rep is None:
            bad.append(path.name)
        else:
            rows.append(row(path.stem, rep))
    if not rows:
        print("Отчётов не найдено.", file=sys.stderr)
        return 1

    cols = list(rows[0])
    if args.csv:
        with args.csv.open("w", newline="", encoding="utf-8-sig") as f:
            w = csv.DictWriter(f, fieldnames=cols, delimiter=";")
            w.writeheader()
            w.writerows(rows)
        print(f"CSV: {args.csv}")
    print("| " + " | ".join(cols) + " |")
    print("|" + "---|" * len(cols))
    for r in rows:
        print("| " + " | ".join(str(r[c]) for c in cols) + " |")

    n = len(rows)
    print(f"\nВсего отчётов: {n}")
    print(f"v0 готов: {sum(r['v0 готов'] == 'да' for r in rows)} из {n}")
    print(f"Без AVX: {sum(r['AVX'] == 'НЕТ' for r in rows)}; с GPU NVIDIA/MPS: {sum(r['GPU'] == 'да' for r in rows)}")
    print("Где запускали: " + ", ".join(f"{k} — {v}" for k, v in Counter(r["где"] for r in rows).most_common()))
    if bad:
        print("Не удалось разобрать (попросите прислать блок BEGIN…END целиком): " + ", ".join(bad))
    return 0


if __name__ == "__main__":
    sys.exit(main())
