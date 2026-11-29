# Образы курса RL. Один Dockerfile, цели (--target):
#   base   — Python + uv + Jupyter + TensorBoard           (L0–L2)
#   v0     — + numpy, matplotlib, gymnasium                (L3; практики 1–7)
#   probe  — + torch, MuJoCo, JAX: ТОЛЬКО для диагностики прототипа
#
# Сборка (из корня репозитория):
#   docker build -f docker/Dockerfile --target v0 -t rl-course:v0 .
# Публикация в GHCR — .github/workflows/image.yml или scripts/publish-image.sh
# (см. docs/publishing.md).
#
# Что зафиксировано и чем:
#   базовый образ — тег + sha256-дайджест (multi-arch индекс: amd64 и arm64);
#   uv            — версия + sha256 всех колёс (docker/uv-requirements.txt);
#   Python-пакеты — uv.lock (версии + хеши), установка только `uv sync --locked`.
#   apt-пакетов в v0 нет совсем, поэтому незафиксированных частей в образе нет.
#
# Команда в контейнере: `doctor` — диагностика (Задание 0), см. docker/doctor.

ARG BASE_IMAGE=python:3.13.16-slim-trixie@sha256:70729b46c69b4f1e97c4822c1af3df53a1476cf5ddc6c087c0c10bc3a5678c2f

# --------------------------------------------------------------------------- #
FROM ${BASE_IMAGE} AS base

# venv лежит ВНЕ /workspace: репозиторий подключается в /workspace как папка
# и иначе закрыл бы собой venv из образа.
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    UV_PROJECT_ENVIRONMENT=/opt/venv \
    UV_PYTHON=/usr/local/bin/python3 \
    UV_PYTHON_DOWNLOADS=never \
    UV_LINK_MODE=copy \
    UV_COMPILE_BYTECODE=1 \
    PATH=/opt/venv/bin:$PATH \
    MPLBACKEND=Agg \
    SDL_VIDEODRIVER=dummy \
    PYGAME_HIDE_SUPPORT_PROMPT=1

# Пользователь по умолчанию — UID/GID 1000 (типичный UID первого пользователя
# в Linux и WSL). HOME открыт на запись всем: тогда работает и запуск
# с произвольным `--user $(id -u):$(id -g)`.
RUN groupadd --gid 1000 student \
 && useradd --uid 1000 --gid 1000 --create-home --shell /bin/bash student \
 && chmod 0777 /home/student \
 && mkdir -p /workspace && chown student:student /workspace

COPY docker/uv-requirements.txt /tmp/uv-requirements.txt
RUN python3 -m pip install --no-cache-dir --disable-pip-version-check \
        --require-hashes -r /tmp/uv-requirements.txt \
 && rm /tmp/uv-requirements.txt \
 && uv --version

WORKDIR /opt/rl-course
COPY pyproject.toml uv.lock .python-version ./
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --locked --no-install-project --no-default-groups --group base

# Внутри контейнера окружение только читается: `uv run` не пытается его менять.
ENV UV_NO_SYNC=1 \
    UV_FROZEN=1 \
    RL_COURSE_IMAGE=base

WORKDIR /workspace
EXPOSE 8888 6006
USER student
CMD ["bash"]

# --------------------------------------------------------------------------- #
FROM base AS v0
USER root
WORKDIR /opt/rl-course
RUN --mount=type=cache,target=/root/.cache/uv \
    env -u UV_NO_SYNC -u UV_FROZEN uv sync --locked --no-install-project --no-default-groups \
        --group base --group v0
ENV RL_COURSE_IMAGE=v0

# L5: команда `doctor` и подсказка, если папка курса не подключена.
# Копия doctor.py нужна только на этот случай; обычно запускается версия из репозитория.
COPY scripts/doctor.py /opt/rl-course/scripts/doctor.py
COPY --chmod=0755 docker/doctor /usr/local/bin/doctor
COPY docker/workspace-hint.sh /tmp/workspace-hint.sh
RUN cat /tmp/workspace-hint.sh >> /etc/bash.bashrc && rm /tmp/workspace-hint.sh

WORKDIR /workspace
USER student

# --------------------------------------------------------------------------- #
# Диагностический образ прототипа: проверить torch / MuJoCo / JAX на машинах
# без AVX и с GPU. Тяжёлый (torch из PyPI на amd64 — CUDA-сборка, несколько ГБ).
FROM v0 AS probe
USER root
WORKDIR /opt/rl-course
RUN --mount=type=cache,target=/root/.cache/uv \
    env -u UV_NO_SYNC -u UV_FROZEN uv sync --locked --no-install-project --no-default-groups \
        --group base --group v0 --group probe
ENV RL_COURSE_IMAGE=probe
WORKDIR /workspace
USER student
