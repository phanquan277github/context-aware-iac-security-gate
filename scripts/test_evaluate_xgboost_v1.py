"""Synthetic contracts only: no benchmark fit, no accepted RF/deployment predictions."""
import io
import math
import tempfile
import unittest
from pathlib import Path
from contextlib import redirect_stderr
from unittest.mock import patch
import numpy as np
from experiments.m5_xgboost_v1 import core as c
from scripts import evaluate_xgboost_v1 as cli


class M5SyntheticTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.config = c.config()

    def row(self, i=0):
        return {**{k:values[i%len(values)] for k,values in c.rf.CATEGORIES.items()},
                'check_id':'RULE', 'finding_id':f'finding{i}', 'priority_target_norm':str(i/10),
                'human_rank':'1', 'scenario_id':f's{i}', 'family_id':f'f{i}',
                'artifact_id':f'a{i}', 'source_scenario_id':f'src{i}', 'source_path':f'path{i}', 'relevance_grade':'3'}

    def test_predictor_order_and_no_identifiers_labels(self):
        x = c.frame([self.row()], {'RULE':'3'})
        self.assertEqual(list(x), list(c.rf.PRIMARY_FIELDS))
        self.assertEqual(x.shape, (1,13))
        self.assertTrue(set(x).isdisjoint({'check_id','finding_id','human_rank','priority_target_norm'}))
        self.assertEqual(x.severity_numeric.iloc[0],3)

    def test_unmapped_severity_rejected(self):
        with self.assertRaises(ValueError): c.frame([self.row()], {})

    def test_invalid_severity_rejected(self):
        with self.assertRaises(ValueError): c.frame([self.row()], {'RULE':'0'})

    def test_invalid_literal_rejected(self):
        r=self.row();r['internet_exposure']='safe'
        with self.assertRaises(ValueError): c.frame([r], {'RULE':'3'})

    def test_missing_literal_rejected(self):
        r=self.row();r['logging_missing']=''
        with self.assertRaises(ValueError): c.frame([r], {'RULE':'3'})

    def test_fixed_categories_and_missingness_distinct(self):
        p=c.make_pipeline(self.config)
        enc=p['preprocessing'].transformers[0][1]
        self.assertEqual(enc.categories,[c.rf.CATEGORIES[k] for k in c.rf.CONTEXT_FIELDS])
        self.assertEqual(c.rf.CATEGORIES['privilege_impact'],['0','1','2','3','unknown','not_applicable'])
        self.assertEqual(enc.handle_unknown,'error');self.assertIsNone(enc.drop);self.assertFalse(enc.sparse_output)
        self.assertEqual(p['preprocessing'].remainder,'drop')

    def test_xgb_params_exact(self):
        p=c.make_pipeline(self.config)['model'].get_params()
        for key,value in self.config['xgboost_parameters'].items(): self.assertEqual(p[key],value)
        self.assertEqual(p['random_state'],20261006);self.assertEqual(p['n_jobs'],1)
        self.assertEqual(p['objective'],'reg:squarederror')

    def test_tiny_synthetic_fit_reproducible_47_columns(self):
        x=c.frame([self.row(i) for i in range(12)], {'RULE':'3'})
        y=np.arange(12)/11
        p,q=c.make_pipeline(self.config),c.make_pipeline(self.config)
        p.fit(x,y);q.fit(x,y)
        np.testing.assert_array_equal(p.predict(x),q.predict(x))
        self.assertEqual(len(p['preprocessing'].get_feature_names_out()),47)
        z=p['preprocessing'].transform(x)
        self.assertEqual(z.shape,(12,47));self.assertTrue(np.isfinite(z).all())
        self.assertEqual(list(p.feature_names_in_),list(c.rf.PRIMARY_FIELDS))

    def test_family_leakage_rejected(self):
        a,b=self.row(0),self.row(1);b['family_id']=a['family_id']
        with self.assertRaises(ValueError): c.validate_partition([a],[b])

    def test_source_leakage_rejected(self):
        a,b=self.row(0),self.row(1);b['artifact_id']=a['artifact_id']
        with self.assertRaises(ValueError): c.validate_partition([a],[b])

    def test_disjoint_partition(self):
        c.validate_partition([self.row(0)],[self.row(1)])

    def test_duplicate_and_missing_oof_rejected(self):
        a,b=self.row(0),self.row(1);a['m5_score']=.5;b['m5_score']=.6
        with self.assertRaises(ValueError):c.validate_oof([a,a],[a,b])
        with self.assertRaises(ValueError):c.validate_oof([a],[a,b])

    def test_nonfinite_oof_rejected(self):
        a=self.row();a['m5_score']=float('inf')
        with self.assertRaises(ValueError):c.validate_oof([a],[a])

    def test_expected_rank_preserves_ties(self):
        self.assertEqual(c.expected_ranks([.9,.8,.8,.8,.4]),[1,3,3,3,5])
        self.assertEqual(c.expected_ranks([1]*4),[2.5]*4)

    def test_tie_aware_ndcg_cutoff(self):
        actual=c.rf.scenario_metrics([3,2,1,0],[1,2,3,4],[.5]*4)
        ideal=sum(g/math.log2(i+2) for i,g in enumerate([7,3,1]))
        expected=(11/4)*sum(1/math.log2(i+2) for i in range(3))/ideal
        self.assertAlmostEqual(actual['ndcg_at_3'],expected,places=14)
        self.assertIsNone(actual['ndcg_at_5']);self.assertIsNone(actual['spearman_priority'])

    def test_family_signs_not_scenario_signs(self):
        rows=[dict(family_id=f,paired_difference=1.,eligibility='eligible') for f in ['a','a','b']]
        self.assertEqual(c.stats.exact_family_permutation(rows),(.5,4))

    def test_holm_three(self):
        self.assertEqual(c.stats.holm_adjust({'a':.01,'b':.03,'c':.5}),{'a':.03,'b':.06,'c':.5})

    def test_cluster_bootstrap_unequal_family_duplication(self):
        rows=[dict(family_id=f,paired_difference=d,eligibility='eligible') for f,d in [('a',1.),('a',1.),('b',-1.)]]
        rng=np.random.default_rng(20261007)
        draws=[]
        clusters=[[1.,1.],[-1.]]
        for _ in range(100):
            sample=[v for i in rng.integers(0,2,size=2) for v in clusters[i]]
            draws.append(sum(sample)/len(sample))
        expected=np.quantile(draws,[.025,.975],method='linear')
        np.testing.assert_allclose(c.stats.cluster_bootstrap(rows,replicates=100),expected,rtol=0,atol=1e-15)

    def test_no_real_flag_refuses(self):
        with redirect_stderr(io.StringIO()),self.assertRaises(SystemExit) as e:cli.main([])
        self.assertEqual(e.exception.code,2)

    def test_existing_output_refused_before_preflight(self):
        with tempfile.TemporaryDirectory() as d,patch.object(c,'OUTPUT_ROOT',Path(d)),patch.object(c,'preflight') as pre:
            p=Path(d)/'exists';p.mkdir()
            with self.assertRaises(FileExistsError):c.execute(p)
            pre.assert_not_called()

    def test_output_cannot_escape_extension(self):
        with self.assertRaises(ValueError):c.assert_new_output(Path('/tmp/arbitrary_m5'))

    def test_duplicate_join_rejected(self):
        with self.assertRaises(ValueError):c.unique([self.row(),self.row()],('finding_id',))

    def test_wtl_tolerance_only_classification(self):
        self.assertEqual(c.stats.win_tie_loss(5e-13),'tie')
        self.assertEqual(c.stats.win_tie_loss(2e-12),'win')
        self.assertEqual(c.stats.win_tie_loss(-2e-12),'loss')

if __name__=='__main__':unittest.main()
