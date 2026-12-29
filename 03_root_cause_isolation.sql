USE engine_warranty_analytics;

-- 1A. Confirm actual COPQ & exact component_failed labels (replaces mockup ₹38.2M)
SELECT
    component_failed,
    COUNT(*) AS claim_count,
    ROUND(SUM(repair_cost_inr), 2) AS total_copq_inr,
    ROUND(SUM(repair_cost_inr) / NULLIF(SUM(SUM(repair_cost_inr)) OVER (), 0) * 100, 2) AS copq_share_pct
FROM warranty_claims
GROUP BY component_failed
ORDER BY total_copq_inr DESC;


-- 1B. Check which supplier supplies which part_type (and their delayed counts)
SELECT
    supplier_id,
    part_type,
    COUNT(*) AS shipments_cnt,
    SUM(CASE WHEN actual_delivery_date > promised_date THEN 1 ELSE 0 END) AS delayed_shipments,
    ROUND(AVG(CASE WHEN actual_delivery_date > promised_date THEN 1.0 ELSE 0.0 END) * 100, 1) AS delayed_pct
FROM shipments
GROUP BY supplier_id, part_type
ORDER BY supplier_id, part_type;


-- 2. Delayed vs. On-Time claim rates WITHIN the same plant & shift
--    (Remove the WHERE line if you want to check all part types together,
--     and adjust the string if Query 1A/1B shows a different label.)
WITH engine_claims AS (
    SELECT
        engine_id,
        COUNT(*) AS total_claims,
        SUM(CASE WHEN component_failed = 'Turbocharger' THEN 1 ELSE 0 END) AS turbo_claims
    FROM warranty_claims
    GROUP BY engine_id
)
SELECT
    b.plant_location,
    b.shift,
    CASE
        WHEN s.actual_delivery_date > s.promised_date THEN 'Delayed'
        ELSE 'On-Time'
    END AS delivery_status,
    COUNT(e.engine_id) AS engines_built,
    SUM(COALESCE(ec.turbo_claims, 0)) AS turbo_claim_cnt,
    ROUND(SUM(COALESCE(ec.turbo_claims, 0)) / NULLIF(COUNT(e.engine_id), 0) * 100, 2) AS turbo_claim_rate_pct,
    ROUND(SUM(COALESCE(ec.total_claims, 0)) / NULLIF(COUNT(e.engine_id), 0) * 100, 2) AS overall_claim_rate_pct
FROM shipments s
JOIN production_batches b  ON s.shipment_id = b.shipment_id
JOIN engine_telematics e   ON b.batch_id = e.batch_id
LEFT JOIN engine_claims ec ON e.engine_id = ec.engine_id
WHERE s.part_type = 'Turbocharger'
GROUP BY b.plant_location, b.shift, delivery_status
ORDER BY b.plant_location, b.shift, delivery_status;


-- 3. Supplier check inside Phaltan Night vs. other plant/shifts
--    (Confirms whether Vendor_TurboTech shows higher failure rates outside Night shift)
WITH engine_claims AS (
    SELECT engine_id, COUNT(*) AS total_claims
    FROM warranty_claims
    GROUP BY engine_id
)
SELECT
    s.supplier_id,
    CASE
        WHEN b.plant_location = 'Phaltan_Megasite' AND b.shift = 'Night'
        THEN 'Phaltan_Night'
        ELSE 'Other_Plant_Shift'
    END AS line_group,
    COUNT(e.engine_id) AS engines_built,
    SUM(COALESCE(ec.total_claims, 0)) AS total_claims,
    ROUND(SUM(COALESCE(ec.total_claims, 0)) / NULLIF(COUNT(e.engine_id), 0) * 100, 2) AS claim_rate_pct
FROM shipments s
JOIN production_batches b  ON s.shipment_id = b.shipment_id
JOIN engine_telematics e   ON b.batch_id = e.batch_id
LEFT JOIN engine_claims ec ON e.engine_id = ec.engine_id
GROUP BY s.supplier_id, line_group
ORDER BY line_group, claim_rate_pct DESC;