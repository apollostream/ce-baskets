"""Screenshots for the docs, of a fictional household. Start a copy that cannot read saved entries first:
CE_ENTRY=/tmp/none.rds CE_PORT=7792 ./start.sh   then: python data-raw/screenshots.py   (needs playwright)"""
from playwright.sync_api import sync_playwright
D = "docs/figures/"
V = dict(income=110000, size=3, kids=1, age=45, earners=2, food_home=9600, food_away=5200, housing=27600, utilities=5400, vehicles=0, transport_other=8800, health=3900, entertainment=3100,
         clothing_care=2400, education_childcare=1500, contributions=600, other=7000, a_home=0, a_vehicles=22000, a_bank=18000, a_retirement=65000, a_investments=0, a_other=0, d_home=0, d_vehicles=0, d_student=31000, d_cards=4200, d_other=0)
with sync_playwright() as p:
    b = p.chromium.launch(); g = b.new_page(viewport={"width": 1280, "height": 1190})
    g.goto("http://127.0.0.1:7792"); g.wait_for_selector("#income"); g.wait_for_timeout(2000)
    assert g.input_value("#income") == "", "saved entries are loaded: stop"
    g.evaluate("$('#state')[0].selectize.setValue('CA')"); g.click(".own summary")
    for k, v in V.items(): g.fill("#" + k, str(v))
    g.click("#go"); g.wait_for_selector("#wtab table", timeout=30000); g.wait_for_timeout(3000)
    g.evaluate("window.scrollTo(0,0)"); g.screenshot(path=D + "page-spending.png")
    y = g.evaluate("[...document.querySelectorAll('h2')].find(e=>e.textContent=='Net worth and debt').getBoundingClientRect().top+window.scrollY")
    box = g.locator(".col-sm-8").bounding_box()
    g.screenshot(path=D + "page-wealth.png", full_page=True, clip={"x": box["x"], "y": y - 8, "width": box["width"], "height": 1240})
    b.close()
