-- ============================================================================
-- 01_ddl.sql
-- Implementasi Skema Basis Data Logistik Pengiriman Barang di Indonesia (3NF)
-- DBMS: MySQL 8.0
-- ============================================================================

DROP DATABASE IF EXISTS logistik_db;
CREATE DATABASE logistik_db
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE logistik_db;

-- ----------------------------------------------------------------------------
-- 1. Tabel Staging (menampung data mentah CSV apa adanya sebelum cleaning)
-- ----------------------------------------------------------------------------
CREATE TABLE stg_shipments (
  stg_id                BIGINT AUTO_INCREMENT PRIMARY KEY,
  awb                   VARCHAR(50),
  shipper               VARCHAR(150),
  shipper_address       VARCHAR(255),
  customer_platform     VARCHAR(100),
  payment_method        VARCHAR(50),
  origin_branch         VARCHAR(20),
  destination_branch    VARCHAR(20),
  destination_address   VARCHAR(255),
  requested_pickup_date VARCHAR(50),
  pickup_status         VARCHAR(50),
  actual_pickup_date    VARCHAR(50),
  pickup_delay_days     VARCHAR(50),
  inbound_origin_time   VARCHAR(50),
  outbound_origin_time  VARCHAR(50),
  inbound_dest_time     VARCHAR(50),
  outbound_dest_time    VARCHAR(50),
  delivery_status       VARCHAR(100),
  source_row            VARCHAR(50)
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 2. Tabel Master Independen (6 Entitas)
-- ----------------------------------------------------------------------------
CREATE TABLE SHIPPERS (
  shipper_id   INT AUTO_INCREMENT,
  shipper_name VARCHAR(100) NOT NULL,
  CONSTRAINT pk_shippers PRIMARY KEY (shipper_id),
  CONSTRAINT uk_shippers_name UNIQUE (shipper_name)
) ENGINE=InnoDB;

CREATE TABLE PLATFORMS (
  platform_id   INT AUTO_INCREMENT,
  platform_name VARCHAR(50) NOT NULL,
  CONSTRAINT pk_platforms PRIMARY KEY (platform_id),
  CONSTRAINT uk_platforms_name UNIQUE (platform_name)
) ENGINE=InnoDB;

CREATE TABLE BRANCHES (
  branch_id   INT AUTO_INCREMENT,
  branch_code VARCHAR(5) NOT NULL,
  CONSTRAINT pk_branches PRIMARY KEY (branch_id),
  CONSTRAINT uk_branches_code UNIQUE (branch_code)
) ENGINE=InnoDB;

CREATE TABLE PAYMENT_METHODS (
  payment_method_id   INT AUTO_INCREMENT,
  payment_method_name VARCHAR(20) NOT NULL,
  CONSTRAINT pk_payment_methods PRIMARY KEY (payment_method_id),
  CONSTRAINT uk_payment_methods_name UNIQUE (payment_method_name)
) ENGINE=InnoDB;

CREATE TABLE PICKUP_STATUSES (
  pickup_status_id INT AUTO_INCREMENT,
  status_name      VARCHAR(30) NOT NULL,
  CONSTRAINT pk_pickup_statuses PRIMARY KEY (pickup_status_id),
  CONSTRAINT uk_pickup_statuses_name UNIQUE (status_name)
) ENGINE=InnoDB;

CREATE TABLE DELIVERY_STATUSES (
  delivery_status_id INT AUTO_INCREMENT,
  status_name        VARCHAR(50) NOT NULL,
  CONSTRAINT pk_delivery_statuses PRIMARY KEY (delivery_status_id),
  CONSTRAINT uk_delivery_statuses_name UNIQUE (status_name)
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 3. Tabel Master Bertingkat (1 Entitas)
-- ----------------------------------------------------------------------------
CREATE TABLE SHIPPER_ADDRESSES (
  address_id      INT AUTO_INCREMENT,
  shipper_id      INT NOT NULL,
  shipper_address VARCHAR(255) NOT NULL,
  CONSTRAINT pk_shipper_addresses PRIMARY KEY (address_id),
  CONSTRAINT uk_shipper_addr_unique UNIQUE (shipper_id, shipper_address),
  CONSTRAINT fk_shipper_addresses_shipper
    FOREIGN KEY (shipper_id) REFERENCES SHIPPERS (shipper_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 4. Tabel Transaksi Utama (1 Entitas)
-- ----------------------------------------------------------------------------
CREATE TABLE SHIPMENTS (
  awb                   VARCHAR(20) NOT NULL,
  address_id            INT NOT NULL,
  platform_id           INT NOT NULL,
  payment_method_id     INT NOT NULL,
  origin_branch_id      INT NOT NULL,
  destination_branch_id INT NOT NULL,
  pickup_status_id      INT NOT NULL,
  delivery_status_id    INT NULL,
  destination_address   VARCHAR(255) NOT NULL,
  requested_pickup_date DATE NOT NULL,
  actual_pickup_date    DATE NULL,
  pickup_delay_days     INT NULL,
  inbound_origin_time   DATETIME NULL,
  outbound_origin_time  DATETIME NULL,
  inbound_dest_time     DATETIME NULL,
  outbound_dest_time    DATETIME NULL,
  CONSTRAINT pk_shipments PRIMARY KEY (awb),
  CONSTRAINT chk_pickup_delay_nonneg
    CHECK (pickup_delay_days IS NULL OR pickup_delay_days >= 0),
  CONSTRAINT fk_shipments_address
    FOREIGN KEY (address_id) REFERENCES SHIPPER_ADDRESSES (address_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_shipments_platform
    FOREIGN KEY (platform_id) REFERENCES PLATFORMS (platform_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_shipments_payment
    FOREIGN KEY (payment_method_id) REFERENCES PAYMENT_METHODS (payment_method_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_shipments_origin_branch
    FOREIGN KEY (origin_branch_id) REFERENCES BRANCHES (branch_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_shipments_dest_branch
    FOREIGN KEY (destination_branch_id) REFERENCES BRANCHES (branch_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_shipments_pickup_status
    FOREIGN KEY (pickup_status_id) REFERENCES PICKUP_STATUSES (pickup_status_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_shipments_delivery_status
    FOREIGN KEY (delivery_status_id) REFERENCES DELIVERY_STATUSES (delivery_status_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 5. Verifikasi Struktur Tabel (untuk tangkapan layar Bab 3.2)
-- ----------------------------------------------------------------------------
SHOW TABLES;
DESCRIBE SHIPPERS;
DESCRIBE SHIPPER_ADDRESSES;
DESCRIBE PLATFORMS;
DESCRIBE BRANCHES;
DESCRIBE PAYMENT_METHODS;
DESCRIBE PICKUP_STATUSES;
DESCRIBE DELIVERY_STATUSES;
DESCRIBE SHIPMENTS;
