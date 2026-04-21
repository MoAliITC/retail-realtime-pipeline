"""
Real-time retail event generator.

What it does:
  1. Seeds the product catalog (once on first run).
  2. Generates new customers at a low rate.
  3. Streams new orders continuously (EVENTS_PER_SECOND rate).
  4. Randomly advances existing order statuses (simulates fulfilment).

Run:
    python generator.py
    python generator.py --rate 5       # 5 orders/sec
    python generator.py --seed-only    # just seed catalog, no streaming

Press Ctrl+C to stop gracefully.
"""

import argparse
import random
import signal
import sys
import time
import uuid
from datetime import datetime, date

import snowflake.connector
from faker import Faker

from config import SNOWFLAKE, PRODUCTS, COUNTRIES, STATUS_TRANSITIONS, EVENTS_PER_SECOND

fake = Faker()
running = True


# ──────────────────────────────────────────────
# Connection
# ──────────────────────────────────────────────

def get_connection():
    return snowflake.connector.connect(**SNOWFLAKE)


# ──────────────────────────────────────────────
# Seed static data
# ──────────────────────────────────────────────

def seed_products(cur):
    """Insert product catalog if not already present."""
    cur.execute("SELECT COUNT(*) FROM RAW.PRODUCTS")
    if cur.fetchone()[0] > 0:
        print("Products already seeded — skipping.")
        return
    cur.executemany(
        """INSERT INTO RAW.PRODUCTS
           (product_id, product_name, category, price)
           VALUES (%s, %s, %s, %s)""",
        PRODUCTS,
    )
    print(f"  ✓ Seeded {len(PRODUCTS)} products.")


def seed_initial_customers(cur, n=20):
    """Insert n starter customers."""
    cur.execute("SELECT COUNT(*) FROM RAW.CUSTOMERS")
    if cur.fetchone()[0] >= n:
        print(f"Customers already seeded ({n}) — skipping.")
        return
    rows = [
        (
            i + 1,
            fake.first_name(),
            fake.last_name(),
            fake.email(),
            random.choice(COUNTRIES),
            fake.date_between(start_date="-2y", end_date="today").isoformat(),
        )
        for i in range(n)
    ]
    cur.executemany(
        """INSERT INTO RAW.CUSTOMERS
           (customer_id, first_name, last_name, email, country, signup_date)
           VALUES (%s, %s, %s, %s, %s, %s)""",
        rows,
    )
    print(f"  ✓ Seeded {n} customers.")


# ──────────────────────────────────────────────
# Runtime event generators
# ──────────────────────────────────────────────

_customer_counter = 100   # auto-increment beyond the seeded ones


def maybe_add_customer(cur):
    """5% chance to register a new customer each tick."""
    global _customer_counter
    if random.random() > 0.05:
        return
    _customer_counter += 1
    cur.execute(
        """INSERT INTO RAW.CUSTOMERS
           (customer_id, first_name, last_name, email, country, signup_date)
           VALUES (%s, %s, %s, %s, %s, %s)""",
        (
            _customer_counter,
            fake.first_name(),
            fake.last_name(),
            fake.email(),
            random.choice(COUNTRIES),
            date.today().isoformat(),
        ),
    )


def insert_order(cur, customer_ids, product_ids):
    """Insert one new order (status = pending)."""
    order_id  = str(uuid.uuid4())
    customer  = random.choice(customer_ids)
    product   = random.choice(product_ids)
    qty       = random.randint(1, 5)
    cur.execute(
        """INSERT INTO RAW.ORDERS
           (order_id, customer_id, product_id, quantity, order_date, status, created_at)
           VALUES (%s, %s, %s, %s, %s, 'pending', CURRENT_TIMESTAMP())""",
        (order_id, customer, product, qty, date.today().isoformat()),
    )
    return order_id


def advance_order_status(cur):
    """Pick a random non-terminal order and move it forward one status."""
    cur.execute(
        """SELECT order_id, status FROM RAW.ORDERS
           WHERE status NOT IN ('completed', 'returned', 'cancelled')
           ORDER BY RANDOM() LIMIT 1"""
    )
    row = cur.fetchone()
    if not row:
        return
    order_id, current_status = row
    next_statuses = STATUS_TRANSITIONS.get(current_status, [])
    if not next_statuses:
        return
    new_status = random.choice(next_statuses)
    cur.execute(
        "UPDATE RAW.ORDERS SET status = %s WHERE order_id = %s",
        (new_status, order_id),
    )


def fetch_ids(cur):
    cur.execute("SELECT customer_id FROM RAW.CUSTOMERS")
    customer_ids = [r[0] for r in cur.fetchall()]
    product_ids  = [p[0] for p in PRODUCTS]
    return customer_ids, product_ids


# ──────────────────────────────────────────────
# Main loop
# ──────────────────────────────────────────────

def graceful_exit(sig, frame):
    global running
    print("\nStopping generator...")
    running = False


def main(rate: float = EVENTS_PER_SECOND, seed_only: bool = False):
    signal.signal(signal.SIGINT,  graceful_exit)
    signal.signal(signal.SIGTERM, graceful_exit)

    conn = get_connection()
    cur  = conn.cursor()

    print("=== Retail Event Generator ===")
    print("Seeding static data...")
    seed_products(cur)
    seed_initial_customers(cur)
    conn.commit()

    if seed_only:
        print("Seed-only mode — done.")
        cur.close()
        conn.close()
        return

    customer_ids, product_ids = fetch_ids(cur)
    interval   = 1.0 / rate
    tick       = 0

    print(f"\nStreaming {rate} order(s)/sec — press Ctrl+C to stop.\n")

    while running:
        tick += 1
        ts = datetime.now().strftime("%H:%M:%S")

        # Every tick: insert 1 new order
        oid = insert_order(cur, customer_ids, product_ids)

        # Every 3 ticks: advance a random existing order
        if tick % 3 == 0:
            advance_order_status(cur)

        # Every 20 ticks: maybe add a customer + refresh id list
        if tick % 20 == 0:
            maybe_add_customer(cur)
            customer_ids, _ = fetch_ids(cur)

        conn.commit()
        print(f"[{ts}] tick={tick:>6}  order={oid[:8]}…  customers={len(customer_ids)}")

        time.sleep(interval)

    cur.close()
    conn.close()
    print("Generator stopped cleanly.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Retail real-time event generator")
    parser.add_argument("--rate",      type=float, default=EVENTS_PER_SECOND,
                        help="Orders per second (default from .env)")
    parser.add_argument("--seed-only", action="store_true",
                        help="Only seed catalog data, then exit")
    args = parser.parse_args()
    main(rate=args.rate, seed_only=args.seed_only)
