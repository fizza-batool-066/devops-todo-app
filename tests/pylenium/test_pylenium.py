"""The main user flow written with Pylenium."""
import os
import uuid

import pytest
from pylenium.config import PyleniumConfig
from pylenium.driver import Pylenium

BASE_URL = os.environ.get("BASE_URL", "http://frontend:8080")
SHOTS = os.environ.get("SHOTS", "/results")


@pytest.fixture
def py():
    config = PyleniumConfig()
    config.driver.remote_url = "http://selenium:4444"
    browser = Pylenium(config)
    browser.visit(BASE_URL)
    yield browser
    browser.quit()


def test_log_in_and_add_task(py):
    py.get("[name=username]").type(os.environ["APP_USER"])
    py.get("[name=password]").type(os.environ["APP_PASSWORD"])
    py.get("#login-form button").click()
    title = f"Pylenium task {uuid.uuid4().hex[:6]}"
    py.get("[name=title]").type(title)
    py.get("#task-form button").click()
    assert py.contains(title)
    py.webdriver.save_screenshot(f"{SHOTS}/pylenium-tasks.png")
