# Bonus Automation Suite

Three automated tests built with Python `unittest` and `requests` covering:
1. `test_01_chained_booking_lifecycle`: Authenticated Restful-Booker CRUD flow (`POST /auth` -> `POST /booking` -> `GET` -> `PUT` -> `DELETE` -> `GET 404`).
2. `test_02_public_website_and_rooms_api`: Health and inventory verification on `https://automationintesting.online` and `/ui-api/room`.
3. `test_03_checkout_before_checkin_defect_repro`: Reproduces the `checkout < checkin` validation defect (`TC-24`).

## Setup & Run

```powershell
# Set credentials via environment variables (never hardcode in code)
$env:AUTH_USERNAME="<your-username>"
$env:AUTH_PASSWORD="<your-password>"

# Run the suite
python test_suite.py
```

Requires Python 3.10+ and `requests` (`pip install requests`).
