USE bookstore;

CREATE TABLE stores (
    id INT UNSIGNED PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    city VARCHAR(100) NOT NULL,
    address VARCHAR(200) NOT NULL
);

INSERT INTO stores (id, name, city, address) VALUES
    (1, 'Bookstore Moscow', 'Moscow', 'Central Street 1'),
    (2, 'Bookstore SPB', 'Saint Petersburg', 'Central Street 2'),
    (3, 'Bookstore Kazan', 'Kazan', 'Central Street 3'),
    (4, 'Bookstore Sochi', 'Sochi', 'Central Street 4');
