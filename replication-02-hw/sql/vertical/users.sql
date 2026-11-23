USE bookstore;

CREATE TABLE users (
    id INT UNSIGNED PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO users (id, name, email) VALUES
    (1, 'Ivan Ivanov', 'ivan@example.com'),
    (2, 'Petr Petrov', 'petr@example.com'),
    (3, 'Anna Smirnova', 'anna@example.com'),
    (4, 'Maria Sokolova', 'maria@example.com');
