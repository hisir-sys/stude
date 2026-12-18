from classify import classes_for
from scrape import parse

HTML = """<table>
<tr><td>Acad-74/2026Acad-74/2026</td><td>NovemberNovember</td>
<td><a href="https://cbseacademic.nic.in/web_material/Circulars/2026/74_Circular_2026.pdf">Aryabhata Ganit Challenge – 2026</a></td></tr>
<tr><td>136</td><td>DecemberDecember</td>
<td><a href="/web_material/Circulars/2026/136_Circular_2026.pdf">Board Exam 2027 for Class X and XII reg.</a></td></tr>
<tr><td>no link</td><td>May</td><td>x</td></tr></table>"""


def test_parse():
    rows = parse(HTML, "https://cbseacademic.nic.in/circulars.html")
    assert len(rows) == 2
    assert rows[0]["published_at"] == "2026-11-01"
    assert rows[1]["source_url"].startswith("https://cbseacademic.nic.in/web_material")
    assert rows[1]["classes"] == [10, 12]
    assert rows[0]["classes"] == []


def test_classes():
    assert classes_for("Classes IX to XII") == [9, 10, 11, 12]
    assert classes_for("AISSCE 2027 LOC") == [12]
    assert classes_for("Senior Secondary practical") == [11, 12]
    assert classes_for("Teachers workshop") == []
