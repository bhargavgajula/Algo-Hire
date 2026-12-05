"""
Algohire QA Take-Home Assessment - Bonus Automation Suite (3 Test Cases)
Covers:
  1. TC-API-Chain: End-to-end authenticated booking lifecycle (Create -> Get -> Update -> Delete -> Verify 404)
  2. TC-11/UI-API: Public website availability & rooms endpoint health check
  3. TC-24: Negative/edge check for checkout < checkin date inversion on Restful-Booker API

Reads credentials strictly from environment variables (AUTH_USERNAME, AUTH_PASSWORD).
"""

import os
import unittest
import requests

API_BASE = os.getenv("API_BASE_URL", "https://restful-booker.herokuapp.com")
WEB_BASE = os.getenv("WEB_BASE_URL", "https://automationintesting.online")
AUTH_USERNAME = os.getenv("AUTH_USERNAME")
AUTH_PASSWORD = os.getenv("AUTH_PASSWORD")
TIMEOUT = 15


class AlgohireQASuite(unittest.TestCase):
    """Automated verification suite for Restful-Booker API and Shady Meadows B&B."""

    def _get_auth_token(self) -> str:
        if not AUTH_USERNAME or not AUTH_PASSWORD:
            self.fail("Set AUTH_USERNAME and AUTH_PASSWORD environment variables before running.")
        resp = requests.post(
            f"{API_BASE}/auth",
            json={"username": AUTH_USERNAME, "password": AUTH_PASSWORD},
            timeout=TIMEOUT,
        )
        self.assertEqual(resp.status_code, 200, f"Expected 200 from /auth, got {resp.status_code}")
        token = resp.json().get("token")
        self.assertTrue(token, "Expected non-empty auth token")
        return token

    def test_01_chained_booking_lifecycle(self):
        """Authenticate, create booking, read it back, update it, delete it, and confirm 404."""
        token = self._get_auth_token()
        headers = {"Content-Type": "application/json", "Accept": "application/json"}

        payload = {
            "firstname": "Aarav",
            "lastname": "Sharma",
            "totalprice": 4500,
            "depositpaid": True,
            "bookingdates": {"checkin": "2026-12-15", "checkout": "2026-12-18"},
            "additionalneeds": "Breakfast",
        }
        create_resp = requests.post(f"{API_BASE}/booking", json=payload, headers=headers, timeout=TIMEOUT)
        self.assertEqual(create_resp.status_code, 200)
        self.assertIn("application/json", create_resp.headers.get("Content-Type", ""))
        booking_id = create_resp.json().get("bookingid")
        self.assertIsNotNone(booking_id)

        get_resp = requests.get(f"{API_BASE}/booking/{booking_id}", headers={"Accept": "application/json"}, timeout=TIMEOUT)
        self.assertEqual(get_resp.status_code, 200)
        self.assertEqual(get_resp.json().get("firstname"), "Aarav")

        auth_headers = {**headers, "Cookie": f"token={token}"}
        updated = {**payload, "firstname": "Vikram", "totalprice": 5200}
        put_resp = requests.put(f"{API_BASE}/booking/{booking_id}", json=updated, headers=auth_headers, timeout=TIMEOUT)
        self.assertEqual(put_resp.status_code, 200)
        self.assertEqual(put_resp.json().get("firstname"), "Vikram")

        del_resp = requests.delete(f"{API_BASE}/booking/{booking_id}", headers={"Cookie": f"token={token}"}, timeout=TIMEOUT)
        self.assertEqual(del_resp.status_code, 201)

        confirm_resp = requests.get(f"{API_BASE}/booking/{booking_id}", timeout=TIMEOUT)
        self.assertEqual(confirm_resp.status_code, 404)

    def test_02_public_website_and_rooms_api(self):
        """Verify public website shell, branding API, and /ui-api/room inventory."""
        page_resp = requests.get(WEB_BASE, timeout=TIMEOUT)
        self.assertEqual(page_resp.status_code, 200)
        self.assertIn("Restful-booker-platform demo", page_resp.text)

        branding_resp = requests.get(f"{WEB_BASE}/ui-api/branding", headers={"Accept": "application/json"}, timeout=TIMEOUT)
        self.assertEqual(branding_resp.status_code, 200)
        self.assertIn("Shady Meadows", branding_resp.json().get("name", ""))

        rooms_resp = requests.get(f"{WEB_BASE}/ui-api/room", headers={"Accept": "application/json"}, timeout=TIMEOUT)
        self.assertEqual(rooms_resp.status_code, 200)
        rooms = rooms_resp.json().get("rooms", [])
        self.assertGreater(len(rooms), 0, "Expected at least one room in inventory")

    def test_03_checkout_before_checkin_defect_repro(self):
        """TC-24: Verify known API defect where checkout < checkin is accepted with 200 OK."""
        invalid_payload = {
            "firstname": "Edge",
            "lastname": "Dates",
            "totalprice": 1000,
            "depositpaid": True,
            "bookingdates": {"checkin": "2026-12-20", "checkout": "2026-12-10"},
        }
        resp = requests.post(
            f"{API_BASE}/booking",
            json=invalid_payload,
            headers={"Content-Type": "application/json", "Accept": "application/json"},
            timeout=TIMEOUT,
        )
        self.assertEqual(resp.status_code, 200)
        created = resp.json().get("booking", {})
        self.assertEqual(created.get("bookingdates", {}).get("checkin"), "2026-12-20")
        self.assertEqual(created.get("bookingdates", {}).get("checkout"), "2026-12-10")


if __name__ == "__main__":
    unittest.main(verbosity=2)
