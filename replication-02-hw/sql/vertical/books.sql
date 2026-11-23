USE bookstore;

CREATE TABLE books (
    id INT UNSIGNED PRIMARY KEY,
    title VARCHAR(200) NOT NULL,
    author VARCHAR(150) NOT NULL,
    price DECIMAL(10,2) NOT NULL,
    store_id INT UNSIGNED NOT NULL,
    INDEX idx_store_id (store_id)
);

INSERT INTO books (id, title, author, price, store_id) VALUES
    (1, '1984', 'George Orwell', 750.00, 1),
    (2, 'The Hobbit', 'J.R.R. Tolkien', 1200.00, 2),
    (3, 'Dune', 'Frank Herbert', 1500.00, 3),
    (4, 'Fahrenheit 451', 'Ray Bradbury', 850.00, 4);
