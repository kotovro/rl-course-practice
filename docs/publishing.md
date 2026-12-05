# Публикация образа

Образ курса — это `docker/Dockerfile`, цель `v0` (Python 3.13 + numpy, matplotlib,
gymnasium, JupyterLab, TensorBoard). Публикуется в GitHub Container Registry одним
многоархитектурным тегом:

```
ghcr.io/<owner>/rl-course:v0-<тег-выпуска>        например: ghcr.io/kotovro/rl-course:v0-2027f-v0.1
```

Тег выпуска имеет вид `2027f-v0.1`: `<год><семестр>-v<версия>`, регулярное выражение
`^[0-9]{4}[a-z]-v[0-9]+(\.[0-9]+)*$`. Проверяется и в workflow, и в скрипте — опечатка
в теге останавливает публикацию до сборки.

**Теги не перезаписываются.** Если тег в GHCR уже есть, публикация падает с ошибкой:
исправленный образ выпускается новым тегом (`2027f-v0.2`). Так у студентов не меняется
окружение задним числом.

Цели `base` и `probe` в GHCR не публикуются: `base` — служебная, `probe` — диагностическая
(несколько ГБ: torch из PyPI приходит CUDA-сборкой) и нужна только для проверок прототипа.

---

## Путь 1: GitHub Actions (штатный)

Workflow — [`.github/workflows/image.yml`](../.github/workflows/image.yml).

Запуск:

- **пуш тега** `2027f-v0.1` → сборка, проверка и публикация (поле `publish` включается само);
- **вручную**: Actions → `image` → *Run workflow*; поля `release` (обязательно),
  `publish` (по умолчанию **выключено** — только сборка и проверка), `archives`
  (по умолчанию включено).

Что делает job:

1. проверяет формат тега и что такой тег в GHCR ещё не занят;
2. собирает `v0` под `linux/amd64` и загружает в локальный Docker раннера;
3. **проверяет образ**: `doctor --offline --ascii` с подключённой папкой должен дать
   `[OK] v0, практики 1–7: готово`; без папки — завершиться с кодом 1 и написать
   «не подключена в контейнер»; плюс импорт numpy, gymnasium, matplotlib, jupyterlab,
   tensorboard;
4. публикует `linux/amd64,linux/arm64` одним тегом (сборка arm64 идёт через QEMU);
5. собирает `docker save`-архивы для amd64 и arm64 и кладёт их в артефакты
   (`rl-course-v0-<тег>`, хранение 90 дней) — запасной путь для тех, у кого не работает
   `docker pull`.

Требования к раннеру (для своего раннера — переменная репозитория `RUNNER_LABEL`,
по умолчанию `ubuntu-24.04`):

- Docker с buildx и зарегистрированным QEMU (`docker run --privileged --rm tonistiigi/binfmt --install all`);
- право запускать привилегированный контейнер (нужно QEMU);
- ~15 ГБ свободного диска, таймаут job — 90 минут;
- права `packages: write` есть у штатного `GITHUB_TOKEN`.

---

## Путь 2: вручную, без Actions

```bash
scripts/publish-image.sh 2027f-v0.1              # сборка + проверка (только эта архитектура)
scripts/publish-image.sh 2027f-v0.1 --archives   # + архивы docker save в dist/ (amd64 и arm64)
OWNER=kotovro scripts/publish-image.sh 2027f-v0.1 --push   # + публикация amd64+arm64 в GHCR
```

Скрипт по умолчанию **только собирает и проверяет**; в GHCR пишет лишь с флагом `--push`.

Что нужно заранее:

- Docker с buildx; для чужой архитектуры — QEMU:
  `docker run --privileged --rm tonistiigi/binfmt --install all`;
- для `--push`: `docker login ghcr.io -u <логин>` с classic PAT и scope `write:packages`;
- `OWNER=<логин на GitHub>` (иначе образ получил бы имя `ghcr.io/owner/...`).

Переменные: `ARCHES` (по умолчанию `amd64 arm64`), `BASE_IMAGE` (подменить базовый образ —
только для локальной проверки сборки; с `--push` запрещено), `BUILD_FLAGS` (например,
`--network host` за прокси).

Проверка образа в скрипте та же, что в CI, и её вывод сохраняется в
`runs/doctor-image-check.txt` и `runs/doctor-image-nomount.txt`.

---

## После публикации

1. **Проверить видимость пакета.** Пакет публикуется из репозитория, и при первом
   выпуске (2027f-v0.1, публичный репозиторий) он стал публичным сразу — анонимный
   `docker pull` работает. Перевод репозитория в приватный видимость пакета не
   меняет: после этой операции анонимный доступ проверен и остался. Если пакет
   всё-таки приватный: GitHub → *Packages* → `rl-course` → *Package settings* →
   *Change visibility* → Public; до этого студентам понадобится `docker login`.
2. Проверить, что манифест содержит обе архитектуры:

   ```bash
   docker buildx imagetools inspect ghcr.io/<owner>/rl-course:v0-2027f-v0.1
   ```

3. Проверить запуск ровно так, как это будут делать студенты:

   ```bash
   docker run --rm -it -v "$PWD":/workspace --user "$(id -u):$(id -g)" \
       ghcr.io/<owner>/rl-course:v0-2027f-v0.1 doctor
   ```

4. В `.devcontainer/devcontainer.json` можно заменить `"build"` на
   `"image": "ghcr.io/<owner>/rl-course:v0-2027f-v0.1"` — тогда VS Code не собирает
   образ локально.

---

## Если что-то пошло не так

| Симптом | Что делать |
|---|---|
| `already published` / «Тег ещё не занят» падает | тег занят: исправленный образ — новым тегом, старый не перезаписывать |
| образ собран, но `doctor` в CI не дал «готово» | смотреть лог шага «Проверка образа», воспроизвести локально (`docker run … doctor --ascii`) |
| шаг сборки arm64 падает | на раннере не зарегистрирован QEMU (`tonistiigi/binfmt`) |
| образ плохой, а тег уже опубликован | удалить версию пакета в GitHub → *Packages* → *Manage versions*, выпустить новый тег |
| `docker pull` просит логин | пакет всё ещё приватный (см. шаг 1 выше) |

## Локальная проверка перед публикацией

```bash
docker build -f docker/Dockerfile --target v0 -t rl-course:v0 .
docker run --rm -v "$PWD":/workspace --user "$(id -u):$(id -g)" rl-course:v0 doctor
uv run --group v0 python scripts/doctor.py     # без Docker
```

Докер-сборка идёт с `--target`: без него Docker соберёт **последнюю** стадию (`probe`,
несколько ГБ).
