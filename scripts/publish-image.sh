#!/usr/bin/env bash
# Ручная сборка, проверка и публикация образа v0 — без GitHub Actions.
# По умолчанию ТОЛЬКО собирает и проверяет; в GHCR публикует лишь с --push.
#
#   scripts/publish-image.sh 2027f-v0.1              # сборка + проверка (архитектура этой машины)
#   scripts/publish-image.sh 2027f-v0.1 --archives   # + архивы docker save в dist/ (amd64 и arm64)
#   OWNER=<логин-на-GitHub> scripts/publish-image.sh 2027f-v0.1 --push
#                                                    # + публикация amd64+arm64 в ghcr.io/<логин>/rl-course
#
# Что нужно:
#   * Docker с buildx (Docker Desktop или docker-ce + docker-buildx-plugin);
#   * для arm64 на x86 (и наоборот) — эмуляция QEMU, один раз на машину:
#       docker run --privileged --rm tonistiigi/binfmt --install all
#   * для --push: `docker login ghcr.io -u <логин>` с токеном (classic PAT, scope write:packages).
#
# Переменные окружения (необязательно):
#   ARCHES       архитектуры для архивов, по умолчанию "amd64 arm64";
#   BASE_IMAGE   подменить базовый образ (только для проверки сборки, не для публикации);
#   BUILD_FLAGS  дополнительные флаги docker buildx build (например, --network host за прокси).
# Работает в Linux, WSL2 и macOS (bash 3.2 тоже).
set -euo pipefail

die() { echo "ошибка: $*" >&2; exit 1; }

release="${1:-}"
[ -n "$release" ] || die "укажите тег выпуска, например: $0 2027f-v0.1"
shift
push=false
archives=false
for arg in "$@"; do
    case "$arg" in
        --push) push=true ;;
        --archives) archives=true ;;
        *) die "неизвестный параметр: $arg" ;;
    esac
done
printf '%s' "$release" | grep -Eq '^[0-9]{4}[a-z]-v[0-9]+(\.[0-9]+)*$' \
    || die "тег выпуска должен иметь вид 2027f-v0.1, получено: $release"

cd "$(dirname "$0")/.."
owner="$(printf '%s' "${OWNER:-owner}" | tr '[:upper:]' '[:lower:]')"
image="ghcr.io/${owner}/rl-course:v0-${release}"
arches="${ARCHES:-amd64 arm64}"

build=(docker buildx build -f docker/Dockerfile --target v0)
if [ -n "${BASE_IMAGE:-}" ]; then
    $push && die "BASE_IMAGE только для проверки: публиковать можно лишь образ на штатной базе"
    build+=(--build-arg "BASE_IMAGE=${BASE_IMAGE}")
fi
# shellcheck disable=SC2206  # BUILD_FLAGS намеренно разбивается на слова
[ -n "${BUILD_FLAGS:-}" ] && build+=(${BUILD_FLAGS})

echo "== 1. Сборка для этой машины и проверка"
mkdir -p runs   # в свежем клоне её нет: git пустые каталоги не хранит
"${build[@]}" --load -t rl-course:test .
docker run --rm -v "$PWD":/workspace --user "$(id -u):$(id -g)" rl-course:test \
    doctor --offline --ascii | tee runs/doctor-image-check.txt
grep -Eq '^\[OK\] +v0, практики 1–7: готово' runs/doctor-image-check.txt \
    || die "doctor в образе не дал «готово» — см. вывод выше"
if docker run --rm rl-course:test doctor --offline --ascii > runs/doctor-image-nomount.txt 2>&1; then
    die "без подключённой папки doctor должен завершаться с кодом 1"
fi
grep -q 'не подключена в контейнер' runs/doctor-image-nomount.txt \
    || die "нет подсказки про неподключённую папку"
echo "Проверка пройдена."

if $archives; then
    echo "== 2. Архивы docker save: $arches"
    mkdir -p dist
    for arch in $arches; do
        "${build[@]}" --platform "linux/${arch}" --provenance=false --load -t "$image" .
        docker save "$image" | gzip -9 > "dist/rl-course-v0-${release}-${arch}.tar.gz"
    done
    if command -v sha256sum > /dev/null; then sum=(sha256sum); else sum=(shasum -a 256); fi
    (cd dist && "${sum[@]}" ./rl-course-v0-"${release}"-*.tar.gz > SHA256SUMS)
    ls -lh dist
fi

if $push; then
    echo "== 3. Публикация ${image} (amd64 + arm64)"
    [ "$owner" != "owner" ] || die "задайте OWNER=<ваш логин на GitHub>"
    if docker buildx imagetools inspect "$image" > /dev/null 2>&1; then
        die "$image уже опубликован. Теги не перезаписываются: выпустите новый тег."
    fi
    remote="$(git config --get remote.origin.url 2>/dev/null || true)"
    "${build[@]}" --platform linux/amd64,linux/arm64 --provenance=false --push -t "$image" \
        --label "org.opencontainers.image.source=${remote%.git}" \
        --label "org.opencontainers.image.version=${release}" \
        --label "org.opencontainers.image.revision=$(git rev-parse HEAD 2>/dev/null || echo unknown)" \
        .
    echo "Готово: $image"
    echo "Не забудьте сделать пакет публичным: GitHub → Packages → rl-course → Package settings."
else
    echo "Публикация не запрашивалась (нужен флаг --push)."
fi
