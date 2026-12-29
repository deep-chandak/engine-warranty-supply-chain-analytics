USE engine_warranty_analytics;
SET GLOBAL local_infile = 1;

LOAD DATA LOCAL INFILE <repo_path>/data/
INTO TABLE shipments
FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\r\n' IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE '<repo_path>/data/production_batches.csv'
INTO TABLE production_batches
FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\r\n' IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE '<repo_path>/data/engine_telematics.csv'
INTO TABLE engine_telematics
FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\r\n' IGNORE 1 ROWS;

LOAD DATA LOCAL INFILE '<repo_path>/data/warranty_claims.csv'
INTO TABLE warranty_claims
FIELDS TERMINATED BY ',' ENCLOSED BY '"' LINES TERMINATED BY '\r\n' IGNORE 1 ROWS;