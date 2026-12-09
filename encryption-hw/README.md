# Домашнее задание «Защита хоста» — Andrey Lyaschenko

## Лабораторное окружение

Ubuntu 26.04.1 LTS в VirtualBox, ext4, cryptsetup 2.8.4, AppArmor parser 5.0.2. Все операции выполнены на тестовых данных.

## Задание 1. Шифрование домашнего каталога eCryptfs

Установил необходимые пакеты, проверил поддержку eCryptfs ядром и настройки PAM.

```bash
sudo apt install -y ecryptfs-utils keyutils tree
sudo adduser cryptouser
sudo -H -u cryptouser bash -c '
mkdir -p "$HOME/documents"
echo "Netology eCryptfs homework" > "$HOME/document.txt"
echo "Confidential test data" > "$HOME/documents/secret.txt"
echo "Andrey Lyaschenko" > "$HOME/author.txt"
'
sudo sha256sum /home/cryptouser/document.txt /home/cryptouser/documents/secret.txt /home/cryptouser/author.txt | tee results/ecryptfs-before.sha256
```

Исходные файлы и контрольные суммы:

![Исходные данные](screenshots/01-ecryptfs-before.png)

Перед миграцией создал резервную копию и проверил отсутствие активных процессов пользователя.

```bash
sudo install -d -m 700 /root/netology-backup
sudo tar -czf /root/netology-backup/cryptouser-before.tar.gz -C /home cryptouser
sudo ecryptfs-migrate-home -u cryptouser
```

![Миграция](screenshots/02-ecryptfs-migration.png)

Проверил нижележащее зашифрованное хранилище:

```bash
sudo ls -la /home/.ecryptfs/cryptouser/.Private
sudo find /home/.ecryptfs/cryptouser/.Private -type f -print -quit | sudo xargs -r -d '\n' xxd -l 128
```

![Зашифрованные данные](screenshots/03-ecryptfs-encrypted.png)

Выполнил вход под пользователем cryptouser и проверил содержимое файлов.

```bash
su - cryptouser
findmnt -T "$HOME"
cat ~/document.txt ~/documents/secret.txt ~/author.txt
sha256sum ~/document.txt ~/documents/secret.txt ~/author.txt
exit
```

![Расшифрованные данные](screenshots/04-ecryptfs-decrypted.png)

Все три контрольные суммы совпали с исходными. Используется AES с ключом 128 бит и шифрование имён файлов FNEK.

После завершения пользовательских процессов каталог оставался смонтированным, поэтому выполнил обычное ручное размонтирование:

```bash
sudo umount /home/cryptouser
findmnt -M /home/cryptouser
sudo ls /home/.ecryptfs/cryptouser/.Private | head -6
sudo cat /home/cryptouser/document.txt
```

![Закрытое хранилище](screenshots/05-ecryptfs-logged-out.png)

Контрольные суммы: [до](results/ecryptfs-before.sha256), [после](results/ecryptfs-after.sha256).

**Вывод:** домашний каталог зашифрован, исходные данные доступны после авторизации, целостность сохранена. Автоматическое размонтирование в данном эксперименте не сработало, выполнено ручное.

## Задание 2. Шифрование раздела LUKS

Для безопасности основного диска использовал файл-образ 104 МиБ с таблицей GPT и отдельным разделом 100 МиБ.

```bash
sudo apt install -y cryptsetup
mkdir -p ~/encryption-lab
fallocate -l 104M ~/encryption-lab/luks-partition.img
LOOP_DEV=$(sudo losetup --find --show --partscan ~/encryption-lab/luks-partition.img)
printf 'label: gpt\nstart=2048, size=204800, type=linux\n' | sudo sfdisk "$LOOP_DEV"
sudo partprobe "$LOOP_DEV"
sudo udevadm settle
PART="${LOOP_DEV}p1"
lsblk "$LOOP_DEV"
```

![Создание раздела](screenshots/06-luks-disk-created.png)

В эксперименте получено устройство `/dev/loop39p1`, размер 104857600 байт. Перед форматированием проверил соответствие loop-устройства образу и размер раздела.

```bash
sudo cryptsetup luksFormat --type luks2 --cipher aes-xts-plain64 --key-size 512 --hash sha256 --pbkdf argon2id "$PART"
```

![Форматирование LUKS](screenshots/07-luks-format.png)

```bash
sudo cryptsetup luksDump "$PART"
sudo cryptsetup isLuks "$PART"
```

![Заголовок LUKS](screenshots/08-luks-header.png)

| Параметр | Значение |
|---|---|
| Формат | LUKS2 |
| Шифр | aes-xts-plain64 |
| Ключ XTS | 512 бит (2 × 256) |
| PBKDF | Argon2id |
| Память Argon2id | 1024 МиБ |
| Область метаданных и ключевых слотов до начала данных | 16 МиБ |
| Размер отображённого устройства | 84 МиБ |

```bash
sudo cryptsetup open "$PART" netology_luks
sudo cryptsetup status netology_luks
```

![Открытие раздела](screenshots/09-luks-opened.png)

```bash
sudo mkfs.ext4 -L NETOLOGY_LUKS /dev/mapper/netology_luks
sudo mkdir -p /mnt/netology_luks
sudo mount /dev/mapper/netology_luks /mnt/netology_luks
sudo chown "$(id -u):$(id -g)" /mnt/netology_luks
findmnt /mnt/netology_luks
df -h /mnt/netology_luks
```

![Монтирование ext4](screenshots/10-luks-mounted.png)

```bash
echo "Netology LUKS homework" > /mnt/netology_luks/document.txt
echo "Confidential encrypted data" > /mnt/netology_luks/secret.txt
echo "Andrey Lyaschenko" > /mnt/netology_luks/author.txt
sha256sum /mnt/netology_luks/*.txt | tee results/luks-before.sha256
sync
```

![Тестовые данные](screenshots/11-luks-original-data.png)

Закрыл том и проверил недоступность файлов, а также прочитал сектор из области зашифрованных данных.

```bash
sudo umount /mnt/netology_luks && sudo cryptsetup close netology_luks
sudo cryptsetup status netology_luks
cat /mnt/netology_luks/document.txt
sudo dd if="$PART" bs=512 skip=32768 count=1 status=none | xxd -l 256
```

![Закрытый том](screenshots/12-luks-closed.png)

Повторно открыл том и проверил целостность.

```bash
sudo cryptsetup open "$PART" netology_luks
sudo mount /dev/mapper/netology_luks /mnt/netology_luks
sha256sum /mnt/netology_luks/*.txt | tee results/luks-after.sha256
sha256sum -c results/luks-before.sha256
diff -s results/luks-before.sha256 results/luks-after.sha256
```

![Проверка целостности](screenshots/13-luks-integrity.png)

Контрольные суммы: [до](results/luks-before.sha256), [после](results/luks-after.sha256).

**Вывод:** раздел 100 МиБ успешно зашифрован LUKS2. После закрытия файлы недоступны через точку монтирования, после повторного открытия все три файла читаются и проходят проверку SHA-256.

## Задание 3 (дополнительное). AppArmor

Выполнил самостоятельный эксперимент с мандатным контролем доступа. Материалы лекционного эксперимента не использовались. Вместо отключения всей системы AppArmor отключил только лабораторный профиль, сохранив защиту остальных приложений.

```bash
sudo apt install -y apparmor-utils apparmor-profiles
systemctl is-active apparmor
sudo aa-status | head -8
apparmor_parser --version
```

![Состояние AppArmor](screenshots/14-apparmor-status.png)

Создал копию программы cat и два файла с одинаковыми правами 644.

```bash
sudo mkdir -p /opt/netology-apparmor
sudo cp /usr/bin/cat /opt/netology-apparmor/lab-cat
echo "Public information" | sudo tee /opt/netology-apparmor/public.txt
echo "Confidential information" | sudo tee /opt/netology-apparmor/secret.txt
sudo chmod 755 /opt/netology-apparmor/lab-cat
sudo chmod 644 /opt/netology-apparmor/*.txt
```

![Доступ до применения профиля](screenshots/15-apparmor-before.png)

Создал [профиль AppArmor](scripts/apparmor-profile):

```text
#include <tunables/global>

/opt/netology-apparmor/lab-cat {
    #include <abstractions/base>
    /opt/netology-apparmor/lab-cat mr,
    /opt/netology-apparmor/public.txt r,
}
```

```bash
sudo cp scripts/apparmor-profile /etc/apparmor.d/opt.netology-apparmor.lab-cat
sudo apparmor_parser -r /etc/apparmor.d/opt.netology-apparmor.lab-cat
sudo aa-enforce /opt/netology-apparmor/lab-cat
```

![Профиль](screenshots/16-apparmor-profile.png)

### Enforce

```bash
/opt/netology-apparmor/lab-cat /opt/netology-apparmor/public.txt
/opt/netology-apparmor/lab-cat /opt/netology-apparmor/secret.txt
echo "Exit code: $?"
sudo journalctl -k --since '5 minutes ago' --no-pager | grep 'apparmor="DENIED"' | grep netology-apparmor
```

![Enforce](screenshots/17-apparmor-enforce.png)

Чтение secret.txt запрещено, код завершения 1, в журнале DENIED.

### Complain

```bash
sudo aa-complain /opt/netology-apparmor/lab-cat
/opt/netology-apparmor/lab-cat /opt/netology-apparmor/secret.txt
echo "Exit code: $?"
sudo journalctl -k --since '5 minutes ago' --no-pager | grep 'apparmor="ALLOWED"' | grep netology-apparmor
```

![Complain](screenshots/18-apparmor-complain.png)

Чтение разрешено, код завершения 0, нарушение политики зарегистрировано как ALLOWED.

### Отключение экспериментального профиля

```bash
sudo aa-disable /opt/netology-apparmor/lab-cat
sudo grep netology-apparmor /sys/kernel/security/apparmor/profiles
/opt/netology-apparmor/lab-cat /opt/netology-apparmor/secret.txt
systemctl is-active apparmor
sudo aa-status | head -3
```

![Отключение профиля](screenshots/19-apparmor-disabled.png)

| Режим | public.txt | secret.txt | Аудит нарушения |
|---|---|---|---|
| До применения | Разрешено | Разрешено | — |
| Enforce | Разрешено | Запрещено | DENIED |
| Complain | Разрешено | Разрешено | ALLOWED |
| Disabled | Разрешено | Разрешено | — |

После отключения лабораторного профиля AppArmor остался активным: 286 профилей, 200 в режиме Enforce.

**Вывод:** AppArmor ограничивает действия конкретной программы независимо от разрешающих прав DAC. Экспериментальный профиль отключён, глобальная защита не отключалась.

## Общий вывод

| Технология | Назначение |
|---|---|
| eCryptfs | Шифрование файлов и имён файлов на уровне файловой системы |
| LUKS | Шифрование блочного устройства |
| AppArmor | Мандатное ограничение действий приложений |

eCryptfs и LUKS защищают данные в закрытом состоянии, а AppArmor ограничивает доступ приложений к ресурсам во время работы системы. Проверки SHA-256 подтвердили сохранность тестовых данных; они не являются встроенной криптографической аутентификацией содержимого тома.
