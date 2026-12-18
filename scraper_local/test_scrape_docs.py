from scrape_docs import parse_sqp, parse_syllabus

SQP = """<table><tr><td><b>Science</b></td>
<td><a href="https://cbseacademic.nic.in/web_material/SQP/ClassX_2026_27/Science-SQP.pdf">SQP</a></td>
<td><a href="https://cbseacademic.nic.in/web_material/SQP/ClassX_2026_27/Science-MS.pdf">MS</a></td></tr>
<tr><td><b>Bhutia</b></td><td><a href="https://x/error.pdf">SQP</a></td><td><a href="https://x/error.pdf">MS</a></td></tr></table>"""

SYL = """<div id="collapse2"><a href="https://cbseacademic.nic.in/web_material/CurriculumMain27/SecPart1/Maths_SecP1X_2026-27.pdf">Mathematics</a>
<a href="https://skilleducation.cbseit.in/skill-education.html?tab=IX">Retail</a></div>
<div id="collapse1"><a href="/web_material/CurriculumMain27/SrSec/Physics.pdf">Physics</a></div>"""


def test_sqp():
    rows = parse_sqp(SQP, "https://cbseacademic.nic.in/SQP.html", 10)
    assert [r["kind"] for r in rows] == ["sample_paper", "marking_scheme"]
    assert rows[0]["title"] == "Science sample paper 2026-27"


def test_syllabus():
    rows = parse_syllabus(SYL, "https://cbseacademic.nic.in/curriculum_2027.html")
    assert [(r["class"], r["title"]) for r in rows] == [
        (10, "Mathematics syllabus 2026-27"),
        (11, "Physics syllabus 2026-27"),
        (12, "Physics syllabus 2026-27"),
    ]
    assert len({r["source_url"] for r in rows}) == 3
