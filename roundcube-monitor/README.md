# roundcube-monitor

Короткий bash-скрипт для мониторинга корпоративного вебмейла Roundcube.

Что делает:
- проверяет, что веб-интерфейс отвечает `200`;
- логинится служебной учёткой и убеждается, что IMAP отвечает (редирект `302` после логина);
- проверяет, что порт IMAP открыт.

## Установка

```bash
sudo install -m 755 roundcube-monitor.sh /usr/local/bin/roundcube-monitor
```

## Cron

```cron
*/5 * * * * /usr/local/bin/roundcube-monitor >> /var/log/roundcube-monitor.log 2>&1
```

Настройки берутся из переменных окружения (`MAIL_HOST`, `MAIL_IMAP`, `WEB_URL`,
`MONITOR_USER`, `MONITOR_PASS`, `ALERT_EMAIL`). Значения по умолчанию —
для стенда `hahack.lab3`.

## Настройки

| Переменная      | Назначение                              | По умолчанию             |
|-----------------|------------------------------------------|--------------------------|
| `MAIL_HOST`     | Имя вебмейла                             | `mail.hahack.lab3`       |
| `MAIL_IMAP`     | URI IMAP-сервера                         | `tls://mx01.hahack.lab3:993` |
| `WEB_URL`       | URL веб-интерфейса                       | `http://${MAIL_HOST}/`   |
| `MONITOR_USER`  | Служебная учётка health-check            | `roundcube-monitor`      |
| `MONITOR_PASS`  | Пароль учётки                            | ..., вынесем в секреты  |
| `ALERT_EMAIL`   | Получатель алертов                       | `devops@hahack.lab3`     |

> TODO: убрать `MONITOR_PASS` из скрипта в systemd-юнит / docker secrets.
> Пока оставили как есть, чтобы дежурные не возились с настройкой.
