from pathlib import Path
import numpy as np
import pandas as pd

# Fixed seed keeps the exact same random numbers if you re-run the script
SEED = 42

# Finds the main Cummins_Analytics folder automatically, then points to data/
ROOT_DIR = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT_DIR / "data"
DATA_DIR.mkdir(parents=True, exist_ok=True)

N_SHIPMENTS = 2_000
N_BATCHES = 1_000
ENGINES_PER_BATCH = 15  # 1,000 * 15 = 15,000 rows
MAX_DATE = pd.Timestamp("2026-12-20")


def main() -> None:
    rng = np.random.default_rng(SEED)

    # ------------------------------------------------------------
    # 1. shipments.csv (2,000 rows)
    # ------------------------------------------------------------
    suppliers = [
        "Vendor_TurboTech",
        "Bharat_Precision",
        "Kuroda_Driveline",
        "Deccan_Forgings",
        "Apex_FuelSystems",
    ]
    supplier_ids = rng.choice(
        suppliers, size=N_SHIPMENTS, p=[0.22, 0.22, 0.20, 0.18, 0.18]
    )

    parts = [
        "Turbocharger",
        "Fuel Injector",
        "Piston Assembly",
        "Oil Pump",
        "EGR Valve",
    ]
    # Vendor_TurboTech mostly supplies Turbochargers and EGR Valves
    part_type = np.where(
        supplier_ids == "Vendor_TurboTech",
        rng.choice(["Turbocharger", "EGR Valve"], size=N_SHIPMENTS, p=[0.82, 0.18]),
        rng.choice(parts, size=N_SHIPMENTS, p=[0.18, 0.26, 0.22, 0.18, 0.16]),
    )

    cost_ranges = {
        "Turbocharger": (32_000, 42_000),
        "Fuel Injector": (14_000, 19_500),
        "Piston Assembly": (18_000, 26_000),
        "Oil Pump": (10_500, 15_000),
        "EGR Valve": (8_500, 13_000),
    }
    unit_cost_inr = np.array(
        [round(float(rng.uniform(*cost_ranges[p])), 2) for p in part_type]
    )

    base_start = pd.Timestamp("2024-06-01")
    promised_offsets = rng.integers(0, 518, size=N_SHIPMENTS)  # Jun 2024 – Oct 2025
    promised_date = base_start + pd.to_timedelta(promised_offsets, unit="D")

    # Root Cause #1: Vendor_TurboTech ships ~8.5 days late on average and short-ships often
    is_turbotech = supplier_ids == "Vendor_TurboTech"
    delay_days = np.where(
        is_turbotech,
        np.clip(np.round(rng.normal(8.5, 4.2, size=N_SHIPMENTS)), -1, 25),
        np.clip(np.round(rng.normal(-1.4, 2.2, size=N_SHIPMENTS)), -6, 9),
    ).astype(int)
    actual_delivery_date = promised_date + pd.to_timedelta(delay_days, unit="D")

    qty_ordered = rng.integers(50, 201, size=N_SHIPMENTS)
    short_prob = np.where(is_turbotech, 0.35, 0.04)
    is_short = rng.random(N_SHIPMENTS) < short_prob
    short_factor = rng.uniform(0.75, 0.96, size=N_SHIPMENTS)
    qty_received = np.where(
        is_short,
        np.maximum(1, np.round(qty_ordered * short_factor)).astype(int),
        qty_ordered,
    )

    shipments = pd.DataFrame(
        {
            "shipment_id": [f"SHP-{i:04d}" for i in range(1, N_SHIPMENTS + 1)],
            "supplier_id": supplier_ids,
            "part_type": part_type,
            "promised_date": promised_date.strftime("%Y-%m-%d"),
            "actual_delivery_date": actual_delivery_date.strftime("%Y-%m-%d"),
            "unit_cost_inr": unit_cost_inr,
            "qty_ordered": qty_ordered,
            "qty_received": qty_received,
        }
    )

    # ------------------------------------------------------------
    # 2. production_batches.csv (1,000 rows)
    # ------------------------------------------------------------
    chosen_idx = rng.choice(N_SHIPMENTS, size=N_BATCHES, replace=False)
    chosen_ship = shipments.iloc[chosen_idx].reset_index(drop=True)
    assembly_date = pd.to_datetime(chosen_ship["actual_delivery_date"]) + pd.to_timedelta(
        rng.integers(2, 15, size=N_BATCHES), unit="D"
    )

    plant_location = rng.choice(
        ["Phaltan_Megasite", "Pune_Kothrud", "Jamshedpur_Plant"],
        size=N_BATCHES,
        p=[0.40, 0.30, 0.30],
    )
    shift = rng.choice(
        ["Day", "Evening", "Night"],
        size=N_BATCHES,
        p=[0.35, 0.33, 0.32],
    )

    batches = pd.DataFrame(
        {
            "batch_id": [f"BAT-{i:04d}" for i in range(1, N_BATCHES + 1)],
            "shipment_id": chosen_ship["shipment_id"].values,
            "plant_location": plant_location,
            "shift": shift,
            "assembly_date": assembly_date.dt.strftime("%Y-%m-%d"),
        }
    )

    # Helper join so we know which supplier fed each batch
    batch_meta = batches.merge(
        shipments[["shipment_id", "supplier_id"]], on="shipment_id", how="left"
    )

    # ------------------------------------------------------------
    # 3. engine_telematics.csv (15,000 rows)
    # ------------------------------------------------------------
    n_engines = N_BATCHES * ENGINES_PER_BATCH
    batch_id_rep = np.repeat(batch_meta["batch_id"].values, ENGINES_PER_BATCH)
    plant_rep = np.repeat(batch_meta["plant_location"].values, ENGINES_PER_BATCH)
    shift_rep = np.repeat(batch_meta["shift"].values, ENGINES_PER_BATCH)
    sup_rep = np.repeat(batch_meta["supplier_id"].values, ENGINES_PER_BATCH)
    asm_rep = pd.to_datetime(
        np.repeat(batch_meta["assembly_date"].values, ENGINES_PER_BATCH)
    )

    # Root Cause #2: Phaltan_Megasite Night Shift has ~41% failure probability vs ~11.3% baseline
    is_phaltan_night = (plant_rep == "Phaltan_Megasite") & (shift_rep == "Night")
    is_tt_batch = sup_rep == "Vendor_TurboTech"

    fail_prob = np.where(is_phaltan_night, 0.41, 0.113) + np.where(
        is_tt_batch, 0.04, 0.0
    )
    is_failed = rng.random(n_engines) < fail_prob

    # Failed engines break down earlier -> lower operating hours and MTBF
    operating_hours = np.where(
        is_failed,
        rng.integers(400, 2_600, size=n_engines),
        rng.integers(1_200, 5_800, size=n_engines),
    )

    # Failing & Phaltan Night engines show hotter exhaust + lower oil pressure
    avg_exhaust_temp_c = np.round(
        rng.normal(465, 22, size=n_engines)
        + np.where(is_phaltan_night, 55, 0)
        + np.where(is_failed, 35, 0),
        1,
    )
    oil_pressure_psi = np.round(
        np.clip(
            rng.normal(54, 4.5, size=n_engines)
            - np.where(is_phaltan_night, 10, 0)
            - np.where(is_failed, 9, 0),
            18.0,
            80.0,
        ),
        1,
    )

    fail_codes = rng.choice(
        ["P0299", "P0524", "P0087", "P0115", "P0401"],
        size=n_engines,
        p=[0.32, 0.25, 0.18, 0.15, 0.10],
    )
    healthy_codes = rng.choice(
        ["NONE", "P0299", "P0401", "P0087"],
        size=n_engines,
        p=[0.90, 0.04, 0.03, 0.03],
    )
    fault_code = np.where(is_failed, fail_codes, healthy_codes)

    engine_ids = np.array([f"ENG-{i:05d}" for i in range(1, n_engines + 1)])

    telematics = pd.DataFrame(
        {
            "engine_id": engine_ids,
            "batch_id": batch_id_rep,
            "operating_hours": operating_hours,
            "avg_exhaust_temp_c": avg_exhaust_temp_c,
            "oil_pressure_psi": oil_pressure_psi,
            "fault_code": fault_code,
        }
    )

    # ------------------------------------------------------------
    # 4. warranty_claims.csv (~2,400 rows)
    # ------------------------------------------------------------
    fail_idx = np.where(is_failed)[0]
    n_claims = len(fail_idx)

    code_to_component = {
        "P0299": "Turbocharger",
        "P0524": "Oil Pump",
        "P0087": "Fuel Injector",
        "P0115": "Cooling Module",
        "P0401": "EGR Valve",
    }
    repair_ranges = {
        "Turbocharger": (45_000, 78_000),
        "Fuel Injector": (22_000, 42_000),
        "Oil Pump": (18_000, 35_000),
        "Cooling Module": (16_000, 32_000),
        "EGR Valve": (14_000, 28_000),
    }

    fail_faults = fault_code[fail_idx]
    component_failed = np.array([code_to_component[c] for c in fail_faults])
    repair_cost_inr = np.array(
        [round(float(rng.uniform(*repair_ranges[comp])), 2) for comp in component_failed]
    )

    hrs_per_day = rng.uniform(7.5, 13.0, size=n_claims)
    days_to_fail = np.maximum(10, np.ceil(operating_hours[fail_idx] / hrs_per_day)).astype(int)
    raw_fail_dt = asm_rep[fail_idx] + pd.to_timedelta(days_to_fail, unit="D")
    failure_date = pd.Series(raw_fail_dt).clip(upper=MAX_DATE).dt.strftime("%Y-%m-%d").values

    regions = rng.choice(
        ["West", "North", "South", "East", "Central"],
        size=n_claims,
        p=[0.30, 0.24, 0.22, 0.12, 0.12],
    )

    claims = pd.DataFrame(
        {
            "claim_id": [f"CLM-{i:04d}" for i in range(1, n_claims + 1)],
            "engine_id": engine_ids[fail_idx],
            "failure_date": failure_date,
            "component_failed": component_failed,
            "repair_cost_inr": repair_cost_inr,
            "region": regions,
        }
    )

    # Save all 4 CSVs inside data/
    shipments.to_csv(DATA_DIR / "shipments.csv", index=False)
    batches.to_csv(DATA_DIR / "production_batches.csv", index=False)
    telematics.to_csv(DATA_DIR / "engine_telematics.csv", index=False)
    claims.to_csv(DATA_DIR / "warranty_claims.csv", index=False)

    # Print quick verification metrics to check later against SQL & Power BI
    tt = shipments[shipments["supplier_id"] == "Vendor_TurboTech"]
    tt_otif = (
        (pd.to_datetime(tt["actual_delivery_date"]) <= pd.to_datetime(tt["promised_date"]))
        & (tt["qty_received"] >= tt["qty_ordered"])
    ).mean() * 100
    pn_rate = is_failed[is_phaltan_night].mean() * 100
    other_rate = is_failed[~is_phaltan_night].mean() * 100
    mtbf = telematics["operating_hours"].sum() / n_claims

    print(f"Saved 4 CSVs to: {DATA_DIR}")
    print(f"  shipments.csv          : {len(shipments):,} rows")
    print(f"  production_batches.csv : {len(batches):,} rows")
    print(f"  engine_telematics.csv  : {len(telematics):,} rows")
    print(f"  warranty_claims.csv    : {len(claims):,} rows")
    print("\n--- Quick Root-Cause Verification ---")
    print(f"Vendor_TurboTech OTIF %           : {tt_otif:.1f}%")
    print(f"Phaltan_Megasite Night Claim Rate : {pn_rate:.1f}% (vs {other_rate:.1f}% other)")
    print(f"Fleet MTBF (Hours)                : {mtbf:,.1f} hrs")
    print(f"Total COPQ (INR)                  : INR {claims['repair_cost_inr'].sum():,.0f}")


if __name__ == "__main__":
    main()