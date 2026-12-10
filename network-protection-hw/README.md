# Домашнее задание к занятию «Защита сети» — Andrey Lyaschenko

## Подготовка

Для выполнения задания использованы две виртуальные машины VirtualBox, объединённые внутренней сетью `netology-lab` (192.168.56.0/24). Все эксперименты проведены в собственной лабораторной сети.

| Параметр | Защищаемая система | Атакующая система |
|---|---|---|
| ОС | Ubuntu 26.04.1 LTS | Kali Linux |
| IP | 192.168.56.10 | 192.168.56.20 |
| Интерфейс | enp0s8 | eth1 |
| ПО | Suricata 8.0.3, Fail2Ban 1.1.0, OpenSSH | Nmap 7.99, Hydra 9.7 |

```mermaid
flowchart LR
 A[Kali Linux] --> B[Внутренняя сеть VirtualBox]
 B --> C[Ubuntu]
 C --> D[Suricata IDS]
 C --> E[OpenSSH]
 E --> F[Fail2Ban]
 F --> G[nftables]
```

Suricata настроена на интерфейс enp0s8. Обновлены правила Emerging Threats Open посредством `suricata-update`: 53 720 активных правил с действием alert. Использован режим IDS.

```yaml
HOME_NET: "[192.168.56.10/32]"
EXTERNAL_NET: "!$HOME_NET"
```

![Подготовка Ubuntu](screenshots/01-environment.png)

![Подготовка Kali](screenshots/02-kali-environment.png)

Jail `sshd` уже был активирован, поэтому редактирование `jail.conf` не потребовалось.

| Параметр Fail2Ban | Значение |
|---|---|
| maxretry | 5 |
| findtime | 600 секунд |
| bantime | 600 секунд |
| Источник событий | systemd journal |
| Межсетевой экран | nftables |

![Начальное состояние Fail2Ban](screenshots/03-fail2ban-initial.png)

[Начальные показатели](results/fail2ban-initial.txt)

## Задание 1. Сканирование портов Nmap

### TCP ACK Scan

```bash
sudo nmap -sA 192.168.56.10
```

Все 1000 проверенных TCP-портов имеют состояние `unfiltered`. Время — 2,90 секунды. ACK Scan позволяет оценить фильтрацию пакетов, но не определяет, открыт или закрыт порт.

![ACK Scan](screenshots/04-nmap-sA.png)

[Результат](results/nmap-sA.txt)

### TCP Connect Scan

```bash
sudo nmap -sT 192.168.56.10
```

Открыты TCP 22 (SSH) и TCP 80 (HTTP), остальные 998 проверенных портов закрыты. Время — 2,69 секунды. Метод использует полноценное TCP-соединение.

![Connect Scan](screenshots/05-nmap-sT.png)

[Результат](results/nmap-sT.txt)

### TCP SYN Scan

```bash
sudo nmap -sS 192.168.56.10
```

Открыты TCP 22 и TCP 80, 998 портов закрыты. Время — 2,71 секунды. Метод определяет состояние порта без завершения полного TCP-рукопожатия.

![SYN Scan](screenshots/06-nmap-sS.png)

[Результат](results/nmap-sS.txt)

### Определение версий служб

```bash
sudo nmap -sV 192.168.56.10
```

| Порт | Служба | Версия |
|---|---|---|
| 22/tcp | SSH | OpenSSH 10.2p1 Ubuntu 2ubuntu3.8 |
| 80/tcp | HTTP | nginx 1.28.3 Ubuntu |

Время — 9,31 секунды. Дополнительно определены версии сетевых служб.

![Определение версий](screenshots/07-nmap-sV.png)

[Результат](results/nmap-sV.txt)

### Анализ Suricata

Для отбора предупреждений использован журнал EVE JSON:

```bash
sudo jq -c 'select(.event_type == "alert" and .src_ip == "192.168.56.20")' /var/log/suricata/eve.json
```

| Сигнатура | Количество |
|---|---:|
| GPL ICMP PING *NIX | 4 |
| ET SCAN Nmap Scripting Engine User-Agent Detected (Nmap Scripting Engine) | 4 |
| ET SCAN Suspicious inbound to mySQL port 3306 | 3 |
| ET SCAN Suspicious inbound to PostgreSQL port 5432 | 3 |
| ET SCAN Suspicious inbound to Oracle SQL port 1521 | 3 |
| ET SCAN Suspicious inbound to MSSQL port 1433 | 3 |
| ET SCAN Potential VNC Scan 5800-5820 | 2 |
| **Всего** | **22** |

18 предупреждений связаны с признаками сканирования, ещё четыре — с ICMP-трафиком, который мог возникнуть при предварительной проверке доступности. Результаты агрегированы; отдельная атрибуция предупреждений каждому режиму Nmap не проводилась.

![События Suricata](screenshots/08-suricata-nmap.png)

- [EVE JSON](logs/suricata-nmap.json)
- [fast.log](logs/suricata-nmap-fast.log)
- [Сводка](results/suricata-nmap-summary.txt)

### Анализ Fail2Ban

```bash
sudo fail2ban-client status sshd
sudo grep -F '192.168.56.20' /var/log/fail2ban.log
```

После сканирования: Currently failed — 0, Total failed — 5, Currently banned — 0, Total banned — 1. Событий от адреса Kali в журнале Fail2Ban нет. Ненулевые счётчики относятся к отдельному эксперименту, описанному ниже.

![Fail2Ban после Nmap](screenshots/09-fail2ban-nmap.png)

[Отфильтрованный журнал (пустой файл)](logs/fail2ban-nmap.log)

**Вывод:** Suricata обнаружила признаки сканирования и активность Nmap Scripting Engine. Fail2Ban не заблокировал Kali, поскольку jail sshd реагирует на нарушения авторизации, а не на сканирование портов.

## Дополнительная проверка Fail2Ban

При подготовке стенда ошибочно выполнено SSH-подключение к самой Ubuntu с несуществующим пользователем kali. Источник — 192.168.56.10. Зарегистрировано пять событий Found, затем блокировка и автоматическая разблокировка:

```text
22:55:57.670 Ban 192.168.56.10
23:05:57.116 Unban 192.168.56.10
```

![Проверка Fail2Ban](screenshots/10-fail2ban-verification.png)

![Журнал SSH](screenshots/11-ssh-verification.png)

- [Журнал Fail2Ban](logs/fail2ban-verification.log)
- [Журнал SSH](logs/ssh-verification.log)
- [Результаты проверки](results/fail2ban-functional-test.txt)

Эти события не относятся к Nmap. Фактическая доступность сети во время данной дополнительной блокировки отдельно не проверялась.

## Задание 2. Проверка защиты SSH с помощью Hydra

### Подготовка

Создан временный пользователь `netology-test` без административных привилегий. SSH-доступ для него ограничен адресом источника 192.168.56.20 и адресом назначения 192.168.56.10. Перед экспериментом выполнено успешное тестовое подключение.

![Конфигурация SSH](screenshots/12-ssh-test-config.png)

[Временная конфигурация](configs/99-netology-lab.conf)

![Тестовая авторизация](screenshots/13-hydra-preparation.png)

Файл users.txt:

```text
netology-test
netology-invalid
```

Файл pass.txt:

```text
LabWrong01
LabWrong02
LabWrong03
LabWrong04
LabWrong05
LabWrong06
```

Использованы заведомо неверные тестовые пароли. Действительный пароль в отчёт не включён.

### Запуск Hydra

```bash
timeout 90s hydra -L users.txt -P pass.txt -t 1 192.168.56.10 ssh
```

Для контролируемого эксперимента использованы один поток и ограничение времени 90 секунд. Запланировано 12 комбинаций (2 пользователя и 6 паролей). Начало — 23:25:36. Число запланированных комбинаций не означает, что все они были проверены.

![Запуск Hydra](screenshots/14-hydra-test.png)

[Вывод Hydra](results/hydra-test.txt)

### Реакция Suricata

Зафиксировано одно предупреждение `ET SCAN Potential SSH Scan`.

| Параметр | Значение |
|---|---|
| SID | 2001219 |
| Revision | 20 |
| Category | Attempted Information Leak |
| Severity | 2 |
| Confidence | Medium |
| Signature severity | Informational |
| Source | 192.168.56.20:59196 |
| Destination | 192.168.56.10:22 |
| Protocol | TCP |
| Action | allowed |
| Время | 23:25:57.863500 |

![Предупреждение Suricata](screenshots/15-suricata-hydra.png)

- [Журнал Suricata](logs/suricata-hydra.json)
- [Подробности сигнатуры](results/suricata-hydra-details.txt)

Действие `allowed` соответствует режиму IDS: предупреждение зарегистрировано, но трафик не заблокирован. Suricata обнаружила признаки подозрительной SSH-активности, а не содержимое зашифрованных паролей.

### Журнал OpenSSH

```bash
sudo journalctl -u ssh.service --since "2026-12-10 23:25:36" --no-pager | grep -F '192.168.56.20'
```

Зарегистрированы события неуспешной авторизации с адреса Kali.

![Журнал авторизации](screenshots/16-ssh-auth-failures.png)

[Журнал SSH](logs/ssh-hydra.log)

### Реакция Fail2Ban

| Показатель | До Hydra | После Hydra | После разблокировки |
|---|---:|---:|---:|
| Currently failed | 0 | 0 | 0 |
| Total failed | 5 | 15 | 15 |
| Currently banned | 0 | 1 | 0 |
| Total banned | 1 | 2 | 2 |

```text
2026-12-10 23:25:59,401 fail2ban.actions [12977]: NOTICE [sshd] Ban 192.168.56.20
```

Зафиксировано десять новых событий фильтра. Количество превысило maxretry, поскольку несколько событий журнала обработаны практически одновременно. Число событий фильтра не обязательно равно числу отдельных попыток ввода пароля.

![Блокировка Kali](screenshots/17-fail2ban-ban.png)

- [До Hydra](results/fail2ban-before-hydra.txt)
- [После Hydra](results/fail2ban-after-hydra.txt)
- [Журнал Fail2Ban](logs/fail2ban-hydra.log)

### Проверка избирательности блокировки

На Kali выполнены команды:

```bash
ping -c 3 192.168.56.10
nc -nvz -w 3 192.168.56.10 22
nc -nvz -w 3 192.168.56.10 80
```

| Проверка | Результат |
|---|---|
| ICMP | Доступен, потери 0%, среднее время 0,609 мс |
| SSH TCP 22 | Connection refused |
| HTTP TCP 80 | Open |

![Проверка блокировки](screenshots/18-ssh-blocked.png)

[Результат сетевой проверки](results/ssh-blocked.txt)

### Автоматическая разблокировка

```text
2026-12-10 23:36:00,285 fail2ban.actions [12977]: NOTICE [sshd] Unban 192.168.56.20
```

По отметкам журнала блокировка продолжалась 600,884 секунды при заданном bantime 600 секунд. Список заблокированных IP стал пустым.

![Автоматическая разблокировка](screenshots/19-fail2ban-unban.png)

[Состояние после разблокировки](results/fail2ban-after-unban.txt)

### Восстановление SSH

```text
2026-12-10T23:36:40+03:00
(UNKNOWN) [192.168.56.10] 22 (ssh) open
```

![Восстановление доступа](screenshots/20-ssh-restored.png)

[Результат проверки](results/ssh-restored.txt)

### Проверка nftables

Во время блокировки выполнена команда `sudo nft list table inet f2b-table`.

```nft
table inet f2b-table {
    set addr-set-sshd {
        type ipv4_addr
        elements = { 192.168.56.20 }
    }
    chain f2b-chain {
        type filter hook input priority filter - 1; policy accept;
        tcp dport 22 ip saddr @addr-set-sshd reject with icmp port-unreachable
    }
}
```

![Правила nftables](screenshots/21-nftables-block.png)

Правило подтверждает блокировку TCP-порта 22 для источника 192.168.56.20 на уровне межсетевого экрана. Остальной трафик этим правилом не блокируется.

### Хронология эксперимента

Все события приведены за 10.12.2026 в часовом поясе UTC+3.

| Время | Событие |
|---|---|
| 23:25:36 | Запуск Hydra |
| 23:25:38 | Первое нарушение |
| 23:25:57.863 | Предупреждение Suricata |
| 23:25:59.401 | Блокировка Fail2Ban |
| 23:31:43 | Проверка nftables |
| 23:32:33 | Проверка доступности ICMP, SSH и HTTP |
| 23:36:00.285 | Автоматическая разблокировка |
| 23:36:40 | Восстановление доступности SSH |

Suricata зарегистрировала предупреждение приблизительно за 1,54 секунды до записи о блокировке Fail2Ban. Эти системы работают независимо: Suricata не инициировала блокировку Fail2Ban.

**Вывод:** Suricata обнаружила признаки подозрительной SSH-активности, Fail2Ban зарегистрировал нарушения авторизации и заблокировал источник через nftables. Проверены избирательность блокировки и автоматическое восстановление доступа.

## Общий вывод

| Критерий | Suricata | Fail2Ban |
|---|---|---|
| Источник данных | Сетевой трафик | Журнал OpenSSH |
| Обнаружение признаков Nmap | Да | Нет в рамках jail sshd |
| Реакция на эксперимент Hydra | Предупреждение | Регистрация нарушений и блокировка |
| Блокировка в данном стенде | Нет (IDS) | Да, через nftables |
| Автоматическое снятие блокировки | Не применяется | Подтверждено |

В ходе работы изучены принципы обнаружения сетевых атак и автоматической блокировки источников нарушений. Эксперименты показали, что Suricata и Fail2Ban дополняют друг друга: первая обеспечивает сетевое обнаружение, второй защищает SSH на основании событий авторизации. Совместное применение повышает защищённость системы.

Отчёт оформлен в общем репозитории домашних работ. Дополнительные проверки nftables, доступности ICMP и HTTP и автоматической разблокировки выполнены сверх основных требований задания.
