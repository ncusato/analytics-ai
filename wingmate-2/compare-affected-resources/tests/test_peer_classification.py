"""Exercise the shipped coverage/threshold query locally with minute-offset fixtures.
SQLite substitutes a table for Oracle JSON_TABLE and a fixed 20-minute clock.
Run: python test_peer_classification.py. No OCI access or third-party modules.
"""
import sqlite3
import unittest
from pathlib import Path

SQL = (Path(__file__).resolve().parents[1] / "files/peer-setup.sql").read_text(encoding="utf-8")
MINUTES = SQL.split("), minutes as (", 1)[1].split("into samples,", 1)[0]
MINUTES = MINUTES.replace("t0+interval '20' minute", "20").replace("t>=t0", "t>=0")
MINUTES = MINUTES.replace("extract(second from t)=0", "cast(t as integer)=t")
MINUTES = MINUTES.replace("min(t) keep (dense_rank last order by value_pct)",
                          "(select min(t) from minutes where value_pct=(select max(value_pct) from minutes))")
CASE = SQL.split("status_text := case ", 1)[1].split(" end;", 1)[0]
QUERY = "with minutes as (" + MINUTES + " from minutes"


def evaluate(rows, streams=1):
    with sqlite3.connect(":memory:") as db:
        db.execute("create table points(t real,val real)")
        db.executemany("insert into points values(?,?)", [(t,v) for t,v in rows if v is not None and 0<=v<=100])
        n,b,peak,peak_t,first,c=db.execute(QUERY).fetchone()
        status=db.execute("select case "+CASE+" end from (select ? samples,? breaches,? conflicts)",(n,b,c)).fetchone()[0]
        if streams>1:
            status=SQL.split("if streams > 1 then",1)[1].split("status_text := '",1)[1].split("'",1)[0]
        return status,n,b,peak,peak_t,first


class PeerTest(unittest.TestCase):
    def test_complete_threshold_and_peak(self):
        self.assertEqual(evaluate([(i,50) for i in range(20)]),('AT OR BELOW',20,0,50,0,None))
        self.assertEqual(evaluate([(1,51),(3,77),(4,77)]),('CROSSED',3,3,77,3,1))

    def test_missing_boundary_and_duplicates(self):
        self.assertEqual(evaluate([(0,0),(0,0),(19,50),(20,99),(-1,99),(5.5,99)])[:4],
                         ('INCOMPLETE: no observed breach',2,0,50))
        self.assertEqual(evaluate([(0,None),(1,101)])[0],'NO DATA')
        self.assertEqual(evaluate([(1,45),(1,62)])[0],'UNKNOWN: conflicting points')
        self.assertEqual(evaluate([(1,51)],2)[0],'UNKNOWN: multiple streams')


if __name__ == "__main__":
    unittest.main()
