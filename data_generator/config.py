import os
from dotenv import load_dotenv

load_dotenv()

SNOWFLAKE = {
    "account":   os.environ["SNOWFLAKE_ACCOUNT"],
    "user":      os.environ["SNOWFLAKE_USER"],
    "password":  os.environ["SNOWFLAKE_PASSWORD"],
    "warehouse": os.getenv("SNOWFLAKE_WAREHOUSE", "RETAIL_WH"),
    "database":  os.getenv("SNOWFLAKE_DATABASE",  "RETAIL_DB"),
    "schema":    "RAW",
    "role":      os.getenv("SNOWFLAKE_ROLE", "TRANSFORMER"),
}

EVENTS_PER_SECOND = float(os.getenv("EVENTS_PER_SECOND", "1"))

# Static catalog — customers and products are seeded once, orders stream continuously.
PRODUCTS = [
    (101, "Laptop Pro 15",          "Electronics",  1499.00),
    (102, "Wireless Mouse",          "Electronics",    29.99),
    (103, "Noise-Cancel Headphones", "Electronics",   249.00),
    (104, "Office Chair",            "Furniture",     329.50),
    (105, "Standing Desk",           "Furniture",     599.00),
    (106, "Coffee Maker",            "Appliances",     89.00),
    (107, "Running Shoes",           "Apparel",       119.00),
    (108, "Backpack",                "Apparel",        65.00),
    (109, "Monitor 27-inch",         "Electronics",   399.00),
    (110, "Mechanical Keyboard",     "Electronics",   149.00),
]

COUNTRIES = ["USA", "UK", "Germany", "France", "Spain",
             "Pakistan", "India", "Japan", "China", "Mexico"]

ORDER_STATUSES      = ["pending", "processing", "shipped", "completed"]
TERMINAL_STATUSES   = ["completed", "returned", "cancelled"]
STATUS_TRANSITIONS  = {
    "pending":    ["processing", "cancelled"],
    "processing": ["shipped",    "cancelled"],
    "shipped":    ["completed",  "returned"],
}
