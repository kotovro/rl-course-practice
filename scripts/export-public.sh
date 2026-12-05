#!/usr/bin/env bash
# Собрать студенческий репозиторий (только задания) из этого репозитория.
#
#   git clone git@github.com:<owner>/rl-course-tasks ../rl-course-tasks
#   scripts/export-public.sh ../rl-course-tasks
#   cd ../rl-course-tasks && git add -A && git commit -m "Практика N" && git push
#
# Целевой каталог очищается полностью (кроме .git) и заполняется заново —
# так из публичного репозитория не утекают ни решения, ни история этого.
set -euo pipefail

target="${1:-}"
[ -n "$target" ] || { echo "укажите путь к клону студенческого репозитория: $0 ../rl-course-tasks" >&2; exit 1; }
[ -d "$target" ] || { echo "нет такого каталога: $target" >&2; exit 1; }

root="$(cd "$(dirname "$0")/.." && pwd)"
target="$(cd "$target" && pwd)"
[ "$target" != "$root" ] || { echo "цель не должна совпадать с этим репозиторием" >&2; exit 1; }

# 1. Чистое поле: всё, кроме .git.
find "$target" -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +

# 2. Файлы окружения и задание 0: без них не работает ни uv-путь, ни `doctor`.
mkdir -p "$target/scripts" "$target/docs"
cp "$root/README.student.md" "$target/README.md"
for f in .gitignore .gitattributes pyproject.toml uv.lock .python-version; do
    cp "$root/$f" "$target/$f"
done
cp "$root/scripts/doctor.py" "$target/scripts/doctor.py"
cp "$root/docs/troubleshooting.md" "$target/docs/troubleshooting.md"

# 3. Практики: всё, кроме решений, результатов и кэшей.
for d in "$root"/practice*/; do
    [ -d "$d" ] || continue
    name="$(basename "$d")"
    ( cd "$d" && find . \
        -path ./solution -prune -o \
        -path ./runs -prune -o \
        -name __pycache__ -prune -o \
        -name '*.ipynb_checkpoints' -prune -o \
        -type f -print ) | while read -r rel; do
        rel="${rel#./}"
        mkdir -p "$target/$name/$(dirname "$rel")"
        cp "$d/$rel" "$target/$name/$rel"
    done
done

echo "студенческий репозиторий собран в $target"
echo "проверьте: git -C \"$target\" status --short"
