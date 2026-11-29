# shellcheck shell=sh disable=SC2016  # $PWD в подсказке — буквально, не подставлять
# Подсказка при входе в интерактивную оболочку контейнера (дописывается в /etc/bash.bashrc).
if [ ! -f /workspace/pyproject.toml ]; then
    printf '\n[rl-course] Папка курса не подключена: /workspace пуст, результаты пропадут вместе с контейнером.\n'
    printf '[rl-course] Выйдите (exit) и запустите из папки репозитория с флагом -v "$PWD":/workspace — см. README.\n\n'
fi
