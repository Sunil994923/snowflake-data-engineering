-- Source OLTP schema (MySQL 8). Airbyte replicates these tables with CDC (binlog).
CREATE DATABASE IF NOT EXISTS shop;
USE shop;

CREATE TABLE customers (
    customer_id   INT PRIMARY KEY AUTO_INCREMENT,
    email         VARCHAR(255) NOT NULL UNIQUE,
    full_name     VARCHAR(255) NOT NULL,
    country_code  CHAR(2)      NOT NULL,
    created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

CREATE TABLE products (
    product_id    INT PRIMARY KEY AUTO_INCREMENT,
    sku           VARCHAR(32)   NOT NULL UNIQUE,
    product_name  VARCHAR(255)  NOT NULL,
    category      VARCHAR(64)   NOT NULL,
    unit_price    DECIMAL(12,2) NOT NULL CHECK (unit_price >= 0),
    is_active     BOOLEAN       NOT NULL DEFAULT TRUE,
    updated_at    DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

CREATE TABLE orders (
    order_id      INT PRIMARY KEY AUTO_INCREMENT,
    customer_id   INT          NOT NULL,
    status        ENUM('pending','paid','shipped','delivered','cancelled','refunded') NOT NULL,
    currency      CHAR(3)      NOT NULL DEFAULT 'USD',
    created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_orders_customer FOREIGN KEY (customer_id) REFERENCES customers (customer_id),
    INDEX idx_orders_updated_at (updated_at)
);

CREATE TABLE order_items (
    order_item_id INT PRIMARY KEY AUTO_INCREMENT,
    order_id      INT           NOT NULL,
    product_id    INT           NOT NULL,
    quantity      INT           NOT NULL CHECK (quantity > 0),
    unit_price    DECIMAL(12,2) NOT NULL CHECK (unit_price >= 0),
    CONSTRAINT fk_items_order   FOREIGN KEY (order_id)   REFERENCES orders (order_id),
    CONSTRAINT fk_items_product FOREIGN KEY (product_id) REFERENCES products (product_id)
);

-- Least-privilege replication user for Airbyte CDC.
-- Local development password only; use a secret manager for real environments.
CREATE USER IF NOT EXISTS 'airbyte'@'%' IDENTIFIED BY 'airbyte_local_only';
GRANT SELECT, RELOAD, SHOW DATABASES, REPLICATION SLAVE, REPLICATION CLIENT ON *.* TO 'airbyte'@'%';
