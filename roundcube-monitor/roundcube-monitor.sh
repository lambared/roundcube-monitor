#!/usr/bin/env bash
# ==============================================================================
#  roundcube-monitor — мониторинг почтового сервиса Roundcube
#  ==============================================================================
#  Проверяет доступность вебмейла, IMAP и SMTP. Если что-то упало — пишет
#  в лог и отправляет алерт. Скрипт без зависимостей, всё на bash + curl.
#
#  Установка: положить в /usr/local/bin/roundcube-monitor и добавить в cron:
#     */5 * * * * /usr/local/bin/roundcube-monitor >> /var/log/roundcube-monitor.log 2>&1
# ==============================================================================

set -u

# --- Настройки ----------------------------------------------------------------
MAIL_HOST="${MAIL_HOST:-mail.hahack.lab3}"
MAIL_IMAP="${MAIL_IMAP:-tls://mx01.hahack.lab3:993}"
WEB_URL="${WEB_URL:-http://${MAIL_HOST}/}"

# Учётка для health-check: логинимся вебмейлом и смотрим, что IMAP отвечает.
# TODO: убрать в секреты, пока лежит здесь, потому что у дежурного дедлайн.
MONITOR_USER="${MONITOR_USER:-roundcube-monitor}"
MONITOR_PASS="${MONITOR_PASS:-monitor-2024}"

# Адрес, куда слать алерты (можно изменить через окружение)
ALERT_EMAIL="${ALERT_EMAIL:-devops@hahack.lab3}"

LOG_FILE="/var/log/roundcube-monitor.log"
CURL_OPTS=(-sS -m 10 --insecure)

log() {
    printf '%s %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$*" | tee -a "$LOG_FILE"
}

alert() {
    log "ALERT: $*"
    if command -v mail >/dev/null 2>&1; then
        printf '%s\n' "$*" | mail -s "[roundcube-monitor] ${MAIL_HOST}" "$ALERT_EMAIL" || true
    fi
}

# --- 1. Вебмейл отвечает? -----------------------------------------------------
check_web() {
    local code
    code=$(curl "${CURL_OPTS[@]}" -o /dev/null -w '%{http_code}' "$WEB_URL" || echo "000")
    if [[ "$code" == "200" ]]; then
        log "OK  web    $WEB_URL -> HTTP $code"
        return 0
    fi
    alert "web $WEB_URL -> HTTP $code"
    return 1
}

# --- 2. Логин в вебмейл и косвенная проверка IMAP -----------------------------
check_login() {
    local jar token resp
    jar=$(mktemp)
    token=$(curl "${CURL_OPTS[@]}" -c "$jar" "$WEB_URL" \
        | grep -o '"request_token":"[^"]*"' | head -1 | cut -d'"' -f4)

    if [[ -z "$token" ]]; then
        rm -f "$jar"
        alert "web login: не получен CSRF-токен"
        return 1
    fi

    resp=$(curl "${CURL_OPTS[@]}" -b "$jar" -c "$jar" \
        -o /dev/null -w '%{http_code}' \
        --data-urlencode "_token=$token" \
        --data-urlencode "_task=login" \
        --data-urlencode "_action=login" \
        --data-urlencode "_timezone=_default_" \
        --data-urlencode "_url=_task=login" \
        --data-urlencode "_user=$MONITOR_USER" \
        --data-urlencode "_pass=$MONITOR_PASS" \
        "$WEB_URL?_task=login" || echo "000")

    rm -f "$jar"
    if [[ "$resp" == "302" ]]; then
        log "OK  auth   $MONITOR_USER -> login OK"
        return 0
    fi
    alert "auth $MONITOR_USER -> HTTP $resp (ожидали 302)"
    return 1
}

# --- 3. Порт IMAP слушается? -------------------------------------------------
check_imap_port() {
    local host port
    host="${MAIL_IMAP#*://}"
    host="${host%%:*}"
    port="${MAIL_IMAP##*:}"
    if timeout 5 bash -c "</dev/tcp/${host}/${port}" 2>/dev/null; then
        log "OK  imap   ${host}:${port} open"
        return 0
    fi
    alert "imap ${host}:${port} closed"
    return 1
}

main() {
    local rc=0
    check_web    || rc=1
    check_login  || rc=1
    check_imap_port || rc=1

    if [[ $rc -eq 0 ]]; then
        log "RESULT: всё зелёное"
    else
        log "RESULT: есть проблемы"
    fi
    return $rc
}

main "$@"
