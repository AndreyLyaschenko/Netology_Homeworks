#!/usr/bin/env bash

set -euo pipefail

db() {
    docker exec "$1" sh -c \
        'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -uroot --table bookstore -e "$1"' \
        sh "$2"
}

echo "===== TEST DATE ====="
date -Iseconds

echo "===== DOCKER CONTAINERS ====="
docker compose ps

echo "===== VERTICAL SHARDING ====="

for table in users books stores
do
    echo "===== VERTICAL: $table ====="
    db "vertical-$table" "SHOW TABLES; SELECT * FROM $table;"
done

echo "===== VERTICAL WRITE TEST ====="

db vertical-users "
START TRANSACTION;
INSERT INTO users (id, name, email)
VALUES (5, 'Test User', 'test@example.com');
SELECT * FROM users WHERE id = 5;
ROLLBACK;
SELECT COUNT(*) AS rows_after_rollback FROM users WHERE id = 5;
"

echo "===== HORIZONTAL SHARDING ====="

for shard in 0 1
do
    for table in users books stores
    do
        echo "===== SHARD $shard / $table ====="

        db "horizontal-shard-$shard" "
            SELECT * FROM $table ORDER BY id;

            SELECT
                COUNT(*) AS total_rows,
                COALESCE(SUM(MOD(id, 2) <> $shard), 0) AS invalid_rows
            FROM $table;
        "
    done
done

echo "===== ROUTING TEST ====="

for id in 1 2 3 4
do
    shard=$((id % 2))

    echo "User ID: $id -> Shard $shard"

    db "horizontal-shard-$shard" \
        "SELECT * FROM users WHERE id = $id;"
done

echo "===== CORRECT WRITE TEST ====="

db horizontal-shard-0 "
START TRANSACTION;
INSERT INTO users (id, name, email)
VALUES (6, 'Test Even', 'even@example.com');
SELECT * FROM users WHERE id = 6;
ROLLBACK;
SELECT COUNT(*) AS rows_after_rollback FROM users WHERE id = 6;
"

echo "===== INVALID WRITE TEST ====="

if output=$(db horizontal-shard-0 "
    START TRANSACTION;
    INSERT INTO users (id, name, email)
    VALUES (5, 'Wrong Shard', 'wrong@example.com');
    ROLLBACK;
" 2>&1)
then
    echo "FAIL: Invalid record was accepted"
    exit 1
else
    echo "$output"

    if grep -q 'ERROR 3819' <<< "$output"
    then
        echo "PASS: Invalid record was rejected"
    else
        echo "FAIL: Unexpected database error"
        exit 1
    fi
fi

echo "===== RESOURCE USAGE ====="
docker stats --no-stream

echo "===== TEST SCRIPT COMPLETED ====="
