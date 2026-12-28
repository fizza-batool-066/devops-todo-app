"""Main user flows with Selenium: login, add item, view list."""
import uuid

import pytest
from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.support import expected_conditions as ec
from selenium.webdriver.support.ui import WebDriverWait

from conftest import PASSWORD, SHOTS, USER


@pytest.fixture
def browser(app_url):
    options = webdriver.ChromeOptions()
    driver = webdriver.Remote("http://selenium:4444", options=options)
    driver.set_window_size(1100, 750)
    driver.get(app_url)
    yield driver
    driver.quit()


def wait(driver):
    return WebDriverWait(driver, 10)


def log_in(driver, password=PASSWORD):
    driver.find_element(By.NAME, "username").send_keys(USER)
    driver.find_element(By.NAME, "password").send_keys(password)
    driver.find_element(By.CSS_SELECTOR, "#login-form button").click()


def add_task(driver, title):
    wait(driver).until(ec.visibility_of_element_located((By.NAME, "title"))).send_keys(title)
    driver.find_element(By.CSS_SELECTOR, "#task-form button").click()


def test_wrong_password_shows_error(browser):
    log_in(browser, "wrong-password")
    wait(browser).until(ec.text_to_be_present_in_element((By.ID, "error"), "Wrong username or password"))


def test_login_shows_board(browser):
    log_in(browser)
    assert wait(browser).until(ec.visibility_of_element_located((By.ID, "board")))


def test_add_and_view_task(browser):
    log_in(browser)
    title = f"Selenium task {uuid.uuid4().hex[:6]}"
    add_task(browser, title)
    wait(browser).until(ec.text_to_be_present_in_element((By.ID, "tasks"), title))
    browser.refresh()
    wait(browser).until(ec.text_to_be_present_in_element((By.ID, "tasks"), title))
    browser.save_screenshot(f"{SHOTS}/selenium-tasks.png")
