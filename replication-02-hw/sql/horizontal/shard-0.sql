USE bookstore;

-- Horizontal shard 0

CREATE TABLE users (
    id INT UNSIGNED PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

ALTER TABLE users ADD CONSTRAINT chk_users_shard CHECK (MOD(id, 2) = 0);

INSERT INTO users (id, name, email) VALUES
    (2, 'Petr Petrov', 'petr@example.com'),
    (4, 'Maria Sokolova', 'maria@example.com');

CREATE TABLE books (
    id INT UNSIGNED PRIMARY KEY,
    title VARCHAR(200) NOT NULL,
    author VARCHAR(150) NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    store_id INT UNSIGNED NOT NULL,
    INDEX idx_store_id (store_id)
);

ALTER TABLE books ADD CONSTRAINT chk_books_shard CHECK (MOD(id, 2) = 0);

INSERT INTO books (id, title, author, price, store_id) VALUES
    (2, 'The Hobbit', 'J.R.R. Tolkien', 1200.00, 2),
    (4, 'Fahrenheit 451', 'Ray Bradbury', 850.00, 4);

CREATE TABLE stores (
    id INT UNSIGNED PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    city VARCHAR(100) NOT NULL,
    address VARCHAR(200) NOT NULL
);

ALTER TABLE stores ADD CONSTRAINT chk_stores_shard CHECK (MOD(id, 2) = 0);

INSERT INTO stores (id, name, city, address) VALUES
    (2, 'Bookstore SPB', 'Saint Petersburg', 'Central Street 2'),
    (4, 'Bookstore Sochi', 'Sochi', 'Central Street 4');
