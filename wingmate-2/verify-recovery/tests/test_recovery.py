"""Local contracts for the delivered SQL; the Oracle-side fixture is check-recovery.sql."""
from pathlib import Path
import json
import re
import sqlite3
import unittest

HERE = Path(__file__).resolve().parents[1]
SQL = (HERE / "files/recovery.sql").read_text(encoding="utf-8")
TEAM = (HERE / "files/recovery-agent.sql").read_text(encoding="utf-8")
# Keep the actual duplicate handling, window functions and acceptance criteria.
TAIL = SQL.split("), minutes as (", 1)[1].split("into breach,pairs,conflicts", 1)[0]
TAIL = TAIL.replace("interval '1' minute", "60").replace("greatest(st,ct)", "max(:st,:ct)")
TAIL = TAIL.replace("t<ct", "t<:ct").replace("t<st", "t<:st")
Q = "with minutes as (" + TAIL + " from ranked"


def verify(points, stop=420, clear=480):
    with sqlite3.connect(":memory:") as db:
        db.execute("create table readings(t integer,pct real)")
        db.executemany("insert into readings values (?,?)", points)
        b, p, c = db.execute(Q, {"st": stop, "ct": clear}).fetchone()
        return b > 0 and p == 1 and c == 0


class TestRecovery(unittest.TestCase):
    def test_paired_observations(self):
        readings = [(60, 9), (180, 77), (420, 38), (540, 24), (600, 18)]
        self.assertTrue(verify(readings))
        self.assertIn("not masked or p.t<stop_utc", SQL)
        self.assertFalse(verify([(t,v) for t,v in readings if t < 420]))
        self.assertFalse(verify([]))

    def test_not_just_a_clear(self):
        for points in [
            [(180, 77)], [(180, 77), (540, 24)], [(180, 77), (540, 24), (660, 18)],
            [(180, 77), (540, 24), (600, 50)], [(180, 77), (540, 24), (600, 18), (660, 71)],
            [(180, 77), (540, 24), (540, 90), (600, 18)], [(540, 24), (600, 18)],
            [(180, 77), (480, 21), (540, 18)], [(180, 77), (540, 21), (540, 21)]
        ]:
            with self.subTest(points=points): self.assertFalse(verify(points))

    def test_same_case_and_no_agent_bypass(self):
        attrs = [json.loads(x) for x in re.findall(r"attributes=>\s*'([^']+)'", TEAM)]
        self.assertEqual([x['function'] for x in attrs if 'function' in x], ['WM5_VISIBLE'])
        self.assertEqual([x['tools'] for x in attrs if 'tools' in x], [['WM5_VISIBLE']])
        self.assertEqual(SQL.count("wm3_case.capture_snapshot("), 1)
        self.assertIn("select clob001,c005 into snap,sid from apex_collections", SQL)
        self.assertIn("visible_doc:=doc", SQL)
        self.assertIn("conv:=dbms_cloud_ai.create_conversation()", SQL)
        self.assertIn("user_prompt=>question", SQL)
        self.assertIn("used and token=expected", SQL)
        self.assertIn("fires<>1 or clears<>1 or other<>0 or ct<=ft", SQL)
        self.assertNotIn("dbms_cloud.send_request", SQL)


if __name__ == "__main__":
    unittest.main()
