# RL course — прототип окружения (v0)

Минимальный прототип инфраструктуры практик: окружение `v0` (практики 1–7) и скрипт
диагностики `scripts/doctor.py`. Материалы практик лежат в `practiceNN/`; пока готов
материал практики 1 — [practice01/](practice01/).

**Репозиториев два, оба публичные.** [rl-course-tasks](https://github.com/kotovro/rl-course-tasks) —
студенческая точка входа: только задания, без решений и без истории. Этот — полный:
окружение, образ, материалы практик вместе с эталонами в `practiceNN/solution/`.
Скрывать эталоны бессмысленно (история git их всё равно помнит), поэтому политика такая:
найденным решением пользоваться можно, сдача от этого не усложняется, но дополнительные
вопросы в ноутбуке обязательны при любой сдаче — они проверяют понимание, а не совпадение
с эталоном. Студенческий репозиторий собирается из этого одной командой
`scripts/export-public.sh <путь-к-клону>` (исходник его README — `README.student.md`),
поэтому расходиться они могут только по ошибке.

```
rl-course/
├── pyproject.toml, uv.lock, .python-version   — единственный источник версий
├── docker/Dockerfile                           — цели base, v0, probe
├── docker/uv-requirements.txt                  — uv с хешами для образа
├── .devcontainer/devcontainer.json             — VS Code «Reopen in Container»
├── .github/workflows/image.yml                 — сборка v0 (amd64+arm64) → GHCR
├── README.student.md                           — README публичного репозитория
├── scripts/doctor.py                           — диагностика, «Задание 0»
├── scripts/publish-image.sh                    — сборка и публикация без Actions
├── scripts/collect_reports.py                  — сводка отчётов по группе
├── scripts/export-public.sh                    — сборка студенческого репозитория
├── docs/troubleshooting.md                     — AVX, ВМ, WSL, GPU
├── docs/publishing.md                          — публикация образа в GHCR
├── practice01/                                 — практика 1: бандиты (+ solution/)
└── runs/                                       — результаты (в .gitignore)
```

## Что зафиксировано

| Что | Версия | Как фиксируется |
|---|---|---|
| Базовый образ | `python:3.13.16-slim-trixie` | тег + sha256-дайджест |
| uv | 0.12.8 | `==` + sha256 колёс |
| Python-пакеты | numpy 2.5.2, matplotlib 3.11.1, gymnasium 1.3.0, jupyterlab 4.6.3, tensorboard 2.21.0 | `==` в `pyproject.toml` + `uv.lock` с хешами |
| Транзитивные | — | `exclude-newer = 2026-09-01` + `uv.lock` |
| Диагностика (`probe`) | torch 2.13.0, mujoco 3.12.0, jax 0.11.1 | так же |

Lock собран сразу для всего, включая `probe`: проверено, что numpy 2.5.2 совместим с torch,
MuJoCo и JAX, и колёса есть для linux/amd64, linux/arm64, macOS arm64, Windows amd64.

---

## Сборка образа

Из корня репозитория (нужен доступ к Docker Hub и PyPI):

```bash
docker build -f docker/Dockerfile --target v0    -t rl-course:v0 .
docker build -f docker/Dockerfile --target probe -t rl-course:probe .   # +5 ГБ: torch/MuJoCo/JAX
```

## Запуск проверки

**Docker** (Linux, WSL2, macOS):

```bash
docker run --rm -it -v "$PWD":/workspace --user "$(id -u):$(id -g)" rl-course:v0 \
    python scripts/doctor.py
```

**Готовый образ из GHCR** — без локальной сборки (текущий выпуск `2027f-v0.1`):

```bash
docker run --rm -it -v "$PWD":/workspace --user "$(id -u):$(id -g)" \
    ghcr.io/kotovro/rl-course:v0-2027f-v0.1 doctor
```

**Без Docker (uv):**

```bash
curl -LsSf https://astral.sh/uv/0.12.8/install.sh | sh     # или: pipx install uv==0.12.8
uv sync --locked                                           # base + v0
uv run python scripts/doctor.py
uv run --group probe python scripts/doctor.py              # + torch/MuJoCo/JAX
```

`doctor.py` работает и на голом системном Python ≥ 3.8 (`python3 scripts/doctor.py`) —
тогда он покажет, чего не хватает. Отчёт печатается на экран и сохраняется в `runs/doctor/`.

**Jupyter:**

```bash
docker run --rm -it -v "$PWD":/workspace --user "$(id -u):$(id -g)" \
    -p 127.0.0.1:8888:8888 rl-course:v0 jupyter lab --ip=0.0.0.0 --no-browser
```

---

## План проверки прототипа

Во всех сценариях нужен полный вывод `doctor.py` (блок `BEGIN … END` в конце).

### 1. Windows + WSL2

1. Склонировать репозиторий **внутрь WSL** (`~/rl-course`), не в `/mnt/c/...`.
2. `docker build … --target v0` и `docker run … doctor.py`. Ожидается: всё 🟢, AVX 🟢,
   «Файловая система» без предупреждения.
3. То же через `uv` прямо в WSL.
4. Если есть GPU NVIDIA: собрать `probe` и запустить с `--gpus all`:
   ```bash
   docker run --rm -it --gpus all -v "$PWD":/workspace --user "$(id -u):$(id -g)" \
       rl-course:probe python scripts/doctor.py
   ```
   Ожидается: `/dev/dxg` 🟢, «NVIDIA CUDA» 🟢, «PyTorch … CUDA: <имя GPU>».
   torch 2.13 из PyPI собран под **CUDA 13** — нужен драйвер NVIDIA для Windows ветки
   580 или новее. Драйвер ставится только в Windows, внутри WSL — ничего.
5. Контрольный опыт: склонировать в `/mnt/c/...` и запустить ещё раз — должно появиться 🟡
   «папка курса на диске Windows».

### 2. Linux VM без GPU и без AVX

1. Сначала голым Python: `python3 scripts/doctor.py --offline` — уже покажет уровень
   процессора (`x86-64-v2` / `x86-64-v1`) и гипервизор.
2. `v0` через Docker и через uv. Ожидается: v0 🟢, AVX 🟡, прогноз v1 🟡.
3. `probe` (Docker или `uv run --group probe`). Ожидается — так это ведёт себя на
   эмулированном процессоре Nehalem (SSE4.2, без AVX):
   - PyTorch 🟢, «CPU-ядра: DEFAULT» (работает без векторных ускорений, медленнее);
   - MuJoCo 🔴 SIGILL;
   - JAX 🔴 «This version of jaxlib was built using AVX instructions».
4. **Важно:** если ВМ показывает `x86-64-v1` (типичный тип CPU `kvm64`/`qemu64`), то не
   работает даже v0: NumPy ≥ 2.4 требует SSE4.2. Это тоже результат, его нужно записать.

### 3. VMware

1. Запустить `doctor.py` в гостевой Linux. В разделе «GPU» есть строка
   «Видеоадаптеры (PCI)»: она показывает, видит ли ВМ физическую карту NVIDIA вообще,
   независимо от драйверов.
2. Ожидание [см. troubleshooting, раздел «GPU в виртуальной машине»]: в VMware Workstation
   будет только «VMware SVGA (виртуальная)» — проброса PCI там нет, CUDA в госте не будет.
   Проброс есть в ESXi (DirectPath I/O).
3. Там же проверить, видит ли гость AVX: VMware Workstation на Windows с включённым Hyper-V
   работает поверх него, и AVX может пропасть так же, как у VirtualBox.

---

## Публикация образа в GHCR

Выпуск — это git-тег вида `2027f-v0.1`: workflow `.github/workflows/image.yml`
собирает `ghcr.io/<owner>/rl-course:v0-<тег>` для amd64 и arm64, проверяет образ
и публикует его. Теги не перезаписываются, поэтому исправление — новый тег.
Подробности и ручной путь без Actions — `docs/publishing.md`.

Текущий выпуск: **`2027f-v0.1`** → `ghcr.io/kotovro/rl-course:v0-2027f-v0.1`.
Пакет публичный, `docker pull` работает без логина. Если очередной выпуск
окажется приватным — GitHub → Packages → `rl-course` → Package settings →
Change visibility.
