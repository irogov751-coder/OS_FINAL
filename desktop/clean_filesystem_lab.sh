#!/usr/bin/env bash
# Полная очистка окружения лабораторной работы после занятий.
# Запускать обычным пользователем: bash clean_filesystem_lab.sh
set -euo pipefail

if (( EUID == 0 )); then
  echo 'Запускайте скрипт обычным пользователем, не через sudo.' >&2
  exit 1
fi

BASE="$HOME/filesystem-lab"
MARKER="$BASE/.managed-by-setup"

# Нельзя удалять каталог, из которого запущен собственный скрипт.
SCRIPT_PATH="$(realpath -- "${BASH_SOURCE[0]}")"
case "$SCRIPT_PATH" in
  "$BASE"/*)
    echo "Переместите скрипт за пределы $BASE перед запуском." >&2
    exit 1
    ;;
esac

if [[ ! -e "$BASE" && ! -L "$BASE" ]]; then
  echo "Окружение $BASE уже удалено."
  exit 0
fi
if [[ -L "$BASE" || ! -d "$BASE" ]]; then
  echo "Небезопасный путь: $BASE" >&2
  exit 1
fi
if [[ ! -f "$MARKER" || -L "$MARKER" ]] || [[ "$(cat -- "$MARKER")" != 'filesystem-lab setup' ]]; then
  echo "Нет ожидаемого маркера $MARKER. Не удаляю чужие данные." >&2
  exit 1
fi

for cmd in sudo umount findmnt; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Не найдена команда: $cmd" >&2
    exit 1
  fi
done

KNOWN_MOUNTS=(
  "$BASE/bind/file_target.txt"
  "$BASE/bind/new_target"
  "$BASE/bind/release_target"
  "$BASE/bind/target"
  "$BASE/mount/tmpfs_new"
  "$BASE/mount/tmpfs_release"
  "$BASE/ram"
  "$BASE/mount/readonly"
  "$BASE/mount/ready"
  "$BASE/mount/reveal"
  "$BASE/mount/mnt"
)

# Если студент добавил собственные монтирования вне подготовленных точек, не трогаем их.
while IFS= read -r target; do
  case "$target" in
    "$BASE"|"$BASE/"*)
      known=false
      for expected in "${KNOWN_MOUNTS[@]}"; do
        if [[ "$target" == "$expected" ]]; then known=true; break; fi
      done
      if [[ "$known" == false ]]; then
        echo "Посторонняя точка монтирования: $target. Очистка отменена." >&2
        exit 1
      fi
      ;;
  esac
done < <(findmnt -rn -o TARGET)

sudo -v
# Снимаем начальные и созданные студентом монтирования.
for target in "${KNOWN_MOUNTS[@]}"; do
  if findmnt -rn -o TARGET | grep -Fx -- "$target" >/dev/null; then
    sudo umount -- "$target"
  fi
done

# Ничего не удаляем, если остались смонтированные файловые системы.
while IFS= read -r target; do
  case "$target" in
    "$BASE"|"$BASE/"*)
      echo "Осталась точка монтирования: $target. Каталог сохранён." >&2
      exit 1
      ;;
  esac
done < <(findmnt -rn -o TARGET)

sudo rm -rf -- "$BASE"
echo "Окружение $BASE полностью удалено."
