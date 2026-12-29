-- ============================================================
-- Engine Quality & Supply Chain Analytics
-- Dialect: MySQL 8.0+
-- ============================================================

CREATE DATABASE IF NOT EXISTS engine_warranty_analytics;
USE engine_warranty_analytics;

-- Create tables in parent-to-child order so Foreign Keys pass
CREATE TABLE shipments (
    shipment_id          VARCHAR(15)   PRIMARY KEY,
    supplier_id          VARCHAR(40)   NOT NULL,
    part_type            VARCHAR(40)   NOT NULL,
    promised_date        DATE          NOT NULL,
    actual_delivery_date DATE          NOT NULL,
    unit_cost_inr        DECIMAL(12,2) NOT NULL CHECK (unit_cost_inr > 0),
    qty_ordered          INT           NOT NULL CHECK (qty_ordered > 0),
    qty_received         INT           NOT NULL CHECK (qty_received >= 0)
);

CREATE TABLE production_batches (
    batch_id       VARCHAR(15) PRIMARY KEY,
    shipment_id    VARCHAR(15) NOT NULL,
    plant_location VARCHAR(40) NOT NULL,
    shift          VARCHAR(15) NOT NULL,
    assembly_date  DATE        NOT NULL,
    FOREIGN KEY (shipment_id) REFERENCES shipments(shipment_id)
);

CREATE TABLE engine_telematics (
    engine_id          VARCHAR(15)  PRIMARY KEY,
    batch_id           VARCHAR(15)  NOT NULL,
    operating_hours    INT          NOT NULL CHECK (operating_hours >= 0),
    avg_exhaust_temp_c DECIMAL(6,1) NOT NULL,
    oil_pressure_psi   DECIMAL(5,1) NOT NULL,
    fault_code         VARCHAR(15)  NOT NULL,
    FOREIGN KEY (batch_id) REFERENCES production_batches(batch_id)
);

CREATE TABLE warranty_claims (
    claim_id         VARCHAR(15)   PRIMARY KEY,
    engine_id        VARCHAR(15)   NOT NULL,
    failure_date     DATE          NOT NULL,
    component_failed VARCHAR(40)   NOT NULL,
    repair_cost_inr  DECIMAL(12,2) NOT NULL CHECK (repair_cost_inr > 0),
    region           VARCHAR(20)   NOT NULL,
    FOREIGN KEY (engine_id) REFERENCES engine_telematics(engine_id)
);

-- Extra indexes for analytical grouping
-- (MySQL InnoDB automatically indexes Foreign Key columns)
CREATE INDEX idx_shipments_supplier      ON shipments(supplier_id);
CREATE INDEX idx_batches_plant_shift     ON production_batches(plant_location, shift);
CREATE INDEX idx_claims_component_region ON warranty_claims(component_failed, region);