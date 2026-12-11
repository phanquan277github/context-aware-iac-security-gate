"""Regression trên artifact thực tế, chỉ chạy đánh giá saved scores."""
import unittest
from urllib.parse import urlparse

import build_viewer as viewer


class DefenseViewerTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = viewer.collect()

    def test_all_artifact_checks_pass(self):
        self.assertEqual(self.data["issues"], [])
        self.assertEqual(len(self.data["scenarios"]), 40)
        self.assertEqual(len(self.data["methods"]), 8)
        self.assertEqual(len(self.data["stats"]), 36)
        self.assertTrue(all(v["expected"] == v["actual"] for v in self.data["pins"].values()))

    def test_tie_crosses_cutoff_in_real_scenario(self):
        spec = self.data["trials"]["tie"]
        self.assertEqual(spec, {"scenario": "P4V1-S002", "method": "M1"})
        result = self.data["scenarios"][spec["scenario"]]["evaluation"][spec["method"]]
        d = result["decomposition"]["3"]
        crossing = next(g for g in d["predicted"] if g["full_end"] > 3)
        self.assertGreater(crossing["size"], len(crossing["positions"]))
        self.assertAlmostEqual(sum(g["contribution"] for g in d["predicted"]), d["dcg"], places=12)
        self.assertAlmostEqual(d["dcg"] / d["idcg"], result["saved_metrics"]["ndcg_at_3"], places=12)

    def test_short_scenario_ndcg_at_five_excluded(self):
        s = self.data["scenarios"]["P4V1-S001"]
        self.assertEqual(len(s["findings"]), 4)
        for evaluation in s["evaluation"].values():
            self.assertIsNone(evaluation["metrics"]["ndcg_at_5"])
            self.assertIsNone(evaluation["saved_metrics"]["ndcg_at_5"])
            self.assertNotIn("5", evaluation["decomposition"])

    def test_spearman_constant_and_full_precision_oof(self):
        m1 = self.data["scenarios"]["P4V1-S001"]["evaluation"]["M1"]
        self.assertTrue(m1["metrics"]["all_scores_tied"])
        self.assertIsNone(m1["metrics"]["spearman_priority"])
        m5 = [v for s in self.data["scenarios"].values() for v in s["evaluation"]["M5"]["scores"]]
        self.assertTrue(any(v < 0 for v in m5))
        self.assertTrue(any(v > 1 for v in m5))

    def test_oof_population_and_family_separation(self):
        folds = self.data["folds"]
        self.assertEqual(len(folds), 5)
        for f in folds.values():
            self.assertFalse(set(f["train"]) & set(f["test"]))
            self.assertEqual(f["train_findings"] + f["test_findings"], self.data["meta"]["findings"])
        for name in ("M3", "M4", "M5", "A1", "A2", "A3"):
            method = self.data["methods"][name]
            self.assertTrue(method["population"]["complete"])
            self.assertEqual(sum(method["fold_counts"].values()), 300)

    def test_checksum_mismatch_is_visible(self):
        evidence = viewer.Evidence()
        path = viewer.BENCH + "benchmark_v1.csv"
        evidence.verify(path, "0" * 64, "test-mismatch")
        self.assertEqual(len(evidence.issues), 1)
        self.assertIn(path, evidence.issues[0])
        self.assertNotEqual(evidence.pins[path]["expected"], evidence.pins[path]["actual"])

    def test_hosted_context_evidence_embedded_offline(self):
        c = self.data["context"]["p8"]
        self.assertEqual((c["scores_changed"], c["expected_ranks_changed"], c["strict_rank_reversal_count"]), (10, 5, 3))
        self.assertEqual(len(self.data["context"]["table"]), 10)
        self.assertTrue(all(urlparse(r["report_url"]).scheme == "https" for r in c["profiles"].values()))
        html = viewer.render({"payload":"</script><script>invalid</script>"})
        self.assertIn(r"\u003c/script>", html)
        self.assertNotIn("</script><script>invalid</script>", html)
        self.assertNotIn('<script src=', html)
        self.assertNotIn('<link rel="stylesheet"', html)


if __name__ == "__main__":
    unittest.main()
