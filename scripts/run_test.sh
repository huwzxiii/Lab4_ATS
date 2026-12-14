#!/usr/bin/env bash
# Запуск навантажувального тесту JMeter у режимі без GUI (CLI) з генерацією HTML-звіту.
#
#   ./scripts/run_test.sh smoke    # 1 користувач, 1 ітерація  – перевірка, що сценарій працює
#   ./scripts/run_test.sh load     # 10 користувачів, розгін 20 с, 3 ітерації – звичайне навантаження
#   ./scripts/run_test.sh peak     # 30 користувачів, розгін 30 с, 2 ітерації – пікове навантаження
#   ./scripts/run_test.sh custom USERS RAMPUP LOOPS
set -euo pipefail

# Переходимо в корінь проєкту
cd "$(dirname "$0")/.."

# ВИДИ ТЕСТІВ: скільки користувачів, за скільки секунд вони стартують, скільки разів проходять сценарій
PROFILE="${1:-smoke}"
case "$PROFILE" in
  smoke)  USERS=1;  RAMPUP=1;  LOOPS=1 ;;   # 1 віртуальний користувач, 1 раз – перевірка, що тест працює
  load)   USERS=10; RAMPUP=20; LOOPS=3 ;;   # 10 віртуальних користувачів за 20 с, по 3 рази – звичайне навантаження
  peak)   USERS=30; RAMPUP=30; LOOPS=2 ;;   # 30 віртуальних користувачів за 30 с, по 2 рази – пікове навантаження
  custom) USERS="${2:?кількість користувачів}"; RAMPUP="${3:?час розгону, с}"; LOOPS="${4:?кількість ітерацій}" ;;
  *) echo "Невідомий профіль: $PROFILE (smoke | load | peak | custom)"; exit 1 ;;
esac

# Перевірка, що JMeter встановлено
if ! command -v jmeter >/dev/null 2>&1; then
  echo "JMeter не знайдено. Встановіть: brew install jmeter"; exit 1
fi

# Назва запуску = профіль + дата і час, щоб результати не перезаписувались
STAMP="$(date +%Y%m%d_%H%M%S)"
NAME="${PROFILE}_${STAMP}"
mkdir -p results report

echo "== Профіль: $PROFILE | користувачів: $USERS | розгін: ${RAMPUP} с | ітерацій: $LOOPS =="

# Сам запуск: -n без GUI, -t тест-план, -q налаштування, -J кількість користувачів,
# -l файл результатів, -e -o згенерувати HTML-звіт у папку report/
jmeter -n \
  -t test-plans/stylus_load_test.jmx \
  -q config/lab4.properties \
  -Jusers="$USERS" -Jrampup="$RAMPUP" -Jloops="$LOOPS" \
  -l "results/${NAME}.jtl" \
  -j "results/${NAME}.log" \
  -e -o "report/${NAME}"

# Посилання на останній звіт, щоб його було легко відкрити
ln -sfn "${NAME}" report/latest

# Підсумок: рахуємо запити і помилки (8-ма колонка .jtl = success true/false)
TOTAL=$(awk -F, 'NR>1' "results/${NAME}.jtl" | wc -l | tr -d ' ')
FAILS=$(awk -F, 'NR>1 && $8!="true"' "results/${NAME}.jtl" | wc -l | tr -d ' ')
echo
if [ "$FAILS" -eq 0 ]; then
  printf '\033[1;32m✅ ТЕСТ ПРОЙШОВ УСПІШНО: виконано запитів – %s, помилок – 0\033[0m\n' "$TOTAL"
else
  printf '\033[1;31m❌ Є ПОМИЛКИ: не пройшли перевірку – %s, усього запитів – %s\033[0m\n' "$FAILS" "$TOTAL"
fi

echo
echo "Результати (JTL): results/${NAME}.jtl"
echo "Лог JMeter:       results/${NAME}.log"
echo "HTML-звіт:        report/${NAME}/index.html"
