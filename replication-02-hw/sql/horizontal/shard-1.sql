USE bookstore;

-- Horizontal shard 1

CREATE TABLE users (
    id INT UNSIGNED PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

ALTER TABLE users ADD CONSTRAINT chk_users_shard CHECK (MOD(id, 2) = 1);

INSERT INTO users (id, name, email) VALUES
    (1, 'Ivan Ivanov', 'ivan@example.com'),
    (3, 'Anna Smirnova', 'anna@example.com');

CREATE TABLE books (
    id INT UNSIGNED PRIMARY KEY,
    title VARCHAR(200) NOT NULL,
    author VARCHAR(150) NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    store_id INT UNSIGNED NOT NULL,
    INDEX idx_store_id (store_id)
);

ALTER TABLE books ADD CONSTRAINT chk_books_shard CHECK (MOD(id, 2) = 1);

INSERT INTO books (id, title, author, price, store_id) VALUES
    (1, '1984', 'George Orwell', 750.00, 1),
    (3, 'Dune', 'Frank Herbert', 1500.00, 3);

CREATE TABLE stores (
    id INT UNSIGNED PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    city VARCHAR(100) NOT NULL,
    address VARCHAR(200) NOT NULL
);

ALTER TABLE stores ADD CONSTRAINT chk_stores_shard CHECK (MOD(id, 2) = 1);

INSERT INTO stores (id, name, city, address) VALUES
    (1, 'Bookstore Moscow', 'Moscow', 'Central Street 1'),
    (3, 'Bookstore Kazan', 'Kazan', 'Central Street 3');
