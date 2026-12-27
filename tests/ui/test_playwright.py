"""The same flows with Playwright, plus complete and delete."""
import uuid

from playwright.sync_api import Page, expect

from conftest import PASSWORD, SHOTS, USER


def log_in(page: Page, url: str):
    page.goto(url)
    page.get_by_label("Username").fill(USER)
    page.get_by_label("Password").fill(PASSWORD)
    page.get_by_role("button", name="Log in").click()


def test_add_complete_and_delete(page: Page, app_url):
    log_in(page, app_url)
    title = f"Playwright task {uuid.uuid4().hex[:6]}"
    page.get_by_label("New task").fill(title)
    page.get_by_role("button", name="Add task").click()
    item = page.locator("#tasks li", has_text=title)
    item.get_by_role("button", name="Done").click()
    expect(item).to_have_class("done")
    page.screenshot(path=f"{SHOTS}/playwright-tasks.png")
    item.get_by_role("button", name="Delete").click()
    expect(item).to_have_count(0)


def test_logout_returns_to_login(page: Page, app_url):
    log_in(page, app_url)
    page.get_by_role("button", name="Log out").click()
    expect(page.get_by_role("button", name="Log in")).to_be_visible()
