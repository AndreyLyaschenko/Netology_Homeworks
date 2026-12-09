# Домашнее задание к занятию «Уязвимости и атаки на информационные системы»

**Andrey Lyaschenko**

## Подготовка лабораторного стенда

Использованы две виртуальные машины Oracle VirtualBox, Nmap 7.98 и Wireshark.

| Параметр | Ubuntu | Metasploitable 2 |
|---|---|---|
| Назначение | Анализ безопасности | Исследуемая система |
| IP-адрес | 192.168.77.10/24 | 192.168.77.20/24 |
| Интерфейс | enp0s8 | eth0 |
| Лабораторная сеть | Internal Network (intnet) | Internal Network (intnet) |

На Metasploitable отсутствует маршрут по умолчанию. На Ubuntu правила nftables запрещают транзитный трафик через enp0s8. Проверка ping показала 0% потерь.

```mermaid
flowchart LR
    A["Ubuntu: 192.168.77.10"] <--> B["intnet: 192.168.77.0/24"]
    B <--> C["Metasploitable 2: 192.168.77.20"]
```

![Маршрутизация Metasploitable](screenshots/00-metasploitable-route.png)

![Проверка сети и nftables](screenshots/01-network.png)

## Задание 1. Обнаружение сетевых служб и уязвимостей

### Сканирование

```bash
sudo nmap -e enp0s8 -sS -sV -n -p- -oA results/02-full-scan 192.168.77.20
```

Параметры: `-e` — интерфейс, `-sS` — SYN-сканирование, `-sV` — определение версий, `-n` — без DNS-разрешения, `-p-` — все TCP-порты 1–65535, `-oA` — сохранение в трёх форматах.

![Полное сканирование](screenshots/02-full-scan.png)

Время сканирования — 247,36 с. Из 65 535 портов открыты 29, закрыты 65 505, фильтруется один (53/TCP).

[Полный результат Nmap](results/02-full-scan.nmap) · [XML](results/02-full-scan.xml) · [Grepable](results/02-full-scan.gnmap)

### Какие сетевые службы разрешены?

| TCP-порт | Служба | Версия или описание |
|---|---|---|
| 21 | FTP | vsftpd 2.3.4 |
| 22 | SSH | OpenSSH 4.7p1 Debian 8ubuntu1 |
| 23 | Telnet | Linux telnetd |
| 25 | SMTP | Postfix smtpd |
| 80 | HTTP | Apache httpd 2.2.8 |
| 111 | RPC | rpcbind 2 |
| 139, 445 | NetBIOS/SMB | Samba smbd |
| 512 | rexec | netkit-rsh rexecd |
| 513 | login | Удалённый вход |
| 514 | rsh | Netkit rshd |
| 1099, 49526 | Java RMI | GNU Classpath grmiregistry |
| 1524 | Bind shell | Metasploitable root shell |
| 2049 | NFS | 2–4 |
| 2121 | FTP | ProFTPD 1.3.1 |
| 3306 | MySQL | 5.0.51a-3ubuntu5 |
| 3632 | distccd | Предположительно |
| 5432 | PostgreSQL | 8.3.0–8.3.7 |
| 5900 | VNC | Протокол 3.3 |
| 6000 | X11 | Доступ запрещён |
| 6667, 6697 | IRC | UnrealIRCd |
| 8009 | AJP13 | Предположительно |
| 8180 | HTTP | Apache Tomcat/Coyote JSP engine 1.1 |
| 8787 | Ruby DRb | Ruby 1.8 |
| 55841 | RPC status | Версия 1 |
| 58974 | mountd | 1–3 |
| 59474 | nlockmgr | 1–4 |

Открытый порт означает доступность сетевой службы, но не обязательно наличие доступа к её функциям без авторизации. Порт 53/TCP имеет статус filtered, поэтому доступность DNS по TCP не подтверждена.

### Какие уязвимости обнаружены?

По результатам определения версий и проверки конфигурации выявлены три потенциальные уязвимости.

#### 1. vsftpd 2.3.4 — CVE-2011-2523

FTP, порт 21/TCP. Уязвимость связана с вредоносной закладкой в скомпрометированном дистрибутиве vsftpd 2.3.4. Возможное последствие — удалённое выполнение команд. Версия обнаружена Nmap; наличие самой закладки отдельно не проверялось.

Источники: [NVD](https://nvd.nist.gov/vuln/detail/CVE-2011-2523), [Exploit-DB 17491](https://www.exploit-db.com/exploits/17491).

#### 2. Samba 3.0.20 — CVE-2007-2447

SMB, порты 139 и 445/TCP. Недостаточная обработка входных данных при использовании параметра `username map script` может привести к удалённому выполнению команд ОС.

На исследуемой машине выполнены команды:

```bash
smbd -V
sudo grep -i 'username map script' /etc/samba/smb.conf
```

Получены результаты:

```text
Version 3.0.20-Debian
username map script = /etc/samba/scripts/mapusers.sh
```

Подтверждены соответствующая версия и наличие связанного с уязвимостью параметра конфигурации.

![Конфигурация Samba](screenshots/04-samba-config.png)

Источники: [NVD](https://nvd.nist.gov/vuln/detail/CVE-2007-2447), [Exploit-DB 16320](https://www.exploit-db.com/exploits/16320).

#### 3. UnrealIRCd 3.2.8.1 — CVE-2010-2075

IRC, порты 6667 и 6697/TCP. Уязвимость связана с вредоносной закладкой в скомпрометированном дистрибутиве. Возможное последствие — удалённое выполнение команд.

```bash
sudo /usr/bin/unrealircd -v
```

```text
Unreal3.2.8.1 build 1.1.1.1.2.26 2009/04/13 11:03:55
```

Версия подтверждена непосредственно на виртуальной машине; наличие закладки отдельно не проверялось.

![Версии Samba и UnrealIRCd](screenshots/03-service-versions.png)

Источники: [NVD](https://nvd.nist.gov/vuln/detail/CVE-2010-2075), [Exploit-DB 13853](https://www.exploit-db.com/exploits/13853).

Эксплуатация уязвимостей не проводилась. Выводы основаны на версиях служб, конфигурации и описаниях CVE.

## Задание 2. Сравнение режимов сканирования

Трафик записывался на интерфейсе enp0s8 с помощью dumpcap (компонент Wireshark). Полученные файлы pcapng открывались в Wireshark.

### SYN-сканирование

```bash
sudo nmap -e enp0s8 -sS -n -Pn -p 21,22,23,53,80,81,443 --reason -oN results/03-syn-scan.txt 192.168.77.20
```

![SYN](screenshots/05-syn.png)

Nmap отправляет SYN. Открытый порт отвечает SYN, ACK, после чего сканирующая машина отправляет RST, не завершая TCP-рукопожатие. Закрытый порт отвечает RST, ACK. Отсутствие ответа в данном эксперименте соответствует filtered.

На скриншоте пакеты 3–5 демонстрируют обмен с открытым портом 21, пакеты 12 и 16 — ответы закрытых портов 443 и 81.

```mermaid
sequenceDiagram
    participant U as Ubuntu
    participant M as Metasploitable
    U->>M: SYN (21)
    M->>U: SYN, ACK
    U->>M: RST
    U->>M: SYN (81)
    M->>U: RST, ACK
```

Время: 1,45 с. [Результат Nmap](results/03-syn-scan.txt) · [Захват](captures/syn.pcapng).

### FIN-сканирование

```bash
sudo nmap -e enp0s8 -sF -n -Pn -p 21,22,23,53,80,81,443 --reason -oN results/04-fin-scan.txt 192.168.77.20
```

![FIN](screenshots/06-fin.png)

Отправляется TCP-пакет с флагом FIN без предварительного соединения. Открытые порты исследуемой системы не отвечают, закрытые возвращают RST, ACK. Отсутствие ответа не позволяет отличить открытый порт от фильтруемого.

Пакеты 9–10 — ответы закрытых портов 443 и 81; пакеты 11–14 — повторные запросы к портам без ответа.

Время: 1,29 с. [Результат Nmap](results/04-fin-scan.txt) · [Захват](captures/fin.pcapng).

### Xmas-сканирование

```bash
sudo nmap -e enp0s8 -sX -n -Pn -p 21,22,23,53,80,81,443 --reason -oN results/05-xmas-scan.txt 192.168.77.20
```

![Xmas](screenshots/07-xmas.png)

В исходящих TCP-пакетах одновременно установлены FIN, PSH и URG. Ответы исследуемой системы совпали с FIN-сканированием: закрытые порты возвращают RST, ACK, открытые не отвечают. Пакеты 3–8 содержат три указанных флага, пакеты 9–10 — ответы закрытых портов.

Время: 1,30 с. [Результат Nmap](results/05-xmas-scan.txt) · [Захват](captures/xmas.pcapng).

### Фактические результаты TCP-сканирования

| Порт | SYN | FIN | Xmas |
|---|---|---|---|
| 21 | open | open\|filtered | open\|filtered |
| 22 | open | open\|filtered | open\|filtered |
| 23 | open | open\|filtered | open\|filtered |
| 53 | filtered | open\|filtered | open\|filtered |
| 80 | open | open\|filtered | open\|filtered |
| 81 | closed | closed | closed |
| 443 | closed | closed | closed |

### UDP-сканирование

```bash
sudo nmap -e enp0s8 -sU -n -Pn -p 53,67,69,111,123,137,138,161,500,2049,9999 --reason -oN results/06-udp-scan.txt 192.168.77.20
```

![UDP](screenshots/08-udp.png)

| UDP-порт | Служба | Состояние | Причина |
|---|---|---|---|
| 53 | DNS | open\|filtered | no-response |
| 67 | DHCP | closed | port-unreach |
| 69 | TFTP | open\|filtered | no-response |
| 111 | rpcbind | open | udp-response |
| 123 | NTP | closed | port-unreach |
| 137 | NetBIOS NS | open | udp-response |
| 138 | NetBIOS DGM | open\|filtered | no-response |
| 161 | SNMP | closed | port-unreach |
| 500 | ISAKMP | closed | port-unreach |
| 2049 | NFS | open | udp-response |
| 9999 | distinct | closed | port-unreach |

Проверено 11 портов: 3 открытых, 5 закрытых, 3 открытых или фильтруемых. Время — 3,80 с.

UDP не использует TCP-флаги и не требует установления соединения. UDP-ответ подтверждает открытый порт; ICMP Destination Unreachable (Type 3, Code 3) от исследуемой машины означает закрытый порт. Отсутствие ответа даёт статус open|filtered.

На скриншоте пакеты 22–27 — ICMP Port Unreachable от Metasploitable, 28, 30 и 32 — ответы NetBIOS, 34 — UDP-ответ с порта 2049, 40 — ответ NFS. Часть ICMP-сообщений отправлена самой Ubuntu, поэтому при анализе учитывается направление передачи.

[Результат Nmap](results/06-udp-scan.txt) · [Захват](captures/udp.pcapng).

### Сравнение режимов

| Характеристика | SYN | FIN | Xmas | UDP |
|---|---|---|---|---|
| Параметр | -sS | -sF | -sX | -sU |
| Протокол | TCP | TCP | TCP | UDP |
| Флаги запроса | SYN | FIN | FIN, PSH, URG | Не применяются |
| Ответ открытого порта | SYN, ACK | Нет ответа | Нет ответа | UDP-ответ или отсутствие ответа |
| Ответ закрытого порта | RST, ACK | RST, ACK | RST, ACK | ICMP Port Unreachable |
| Полное TCP-соединение | Нет | Нет | Нет | Не применяется |
| Время | 1,45 с | 1,29 с | 1,30 с | 3,80 с |

Поведение FIN и Xmas описано для TCP-стека исследуемой системы; другие реализации могут отвечать иначе. Время UDP нельзя напрямую сравнивать с TCP, поскольку проверялось различное количество портов.

## Вывод

В изолированной лабораторной сети выполнено полное TCP-сканирование Metasploitable 2, определены доступные службы и три потенциальные уязвимости. Проведены четыре режима сканирования с записью и анализом сетевого трафика. SYN позволяет различать открытые и закрытые TCP-порты, FIN и Xmas дают неоднозначный результат при отсутствии ответа, а UDP использует ответы прикладных служб и сообщения ICMP.

Дополнительные материалы: [Документация Nmap](https://nmap.org/book/man-port-scanning-techniques.html), [Wireshark](https://www.wireshark.org/docs/), [Exploit-DB](https://www.exploit-db.com/).
