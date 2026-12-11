"""Test QA failure detection using saved/synthetic documents, never model fitting."""
import copy
import json
from pathlib import Path
import sys
import tempfile
import unittest

BASE=Path(__file__).resolve().parent
REPO=BASE.parents[1]
sys.path.insert(0,str(REPO));sys.path.insert(0,str(BASE))
from scripts.run_prototype_gate_v1 import write_exclusive
from verify_matrix import verify_case, operational_projection


class QaOracleTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.addCleanup(self.temp.cleanup)
        self.folder=Path(self.temp.name)
        self.doc=json.loads((REPO/'results/prototype/gate_v1/demo_v1/context_dev.json').read_text())
        self.policy=json.loads((REPO/'results/main_benchmark/phase8_prototype_policy_v1.json').read_text())
        self.case=dict(id='synthetic',context={'environment':'dev','asset_criticality':'low','data_sensitivity':'low'},groups=[1],expected_gate='REVIEW',expected_checks=[],expected_not_failed=[])
        self.record=dict(fixture_source_unchanged=True,existing_file_preserved=True,returncode=10,output_path=str(self.folder/'result.json'))

    def save(self, document=None, lose_row=False):
        d=document or self.doc
        write_exclusive(self.folder/'result.json', d)
        raw=[]
        for x in d['ranked_supported_findings']+d['unsupported_findings']:
            raw.append(dict(check_id=x['check_id'],resource=x['resource'],file_line_range=[x['line_start'],x['line_end']]))
        if lose_row:raw.pop()
        (self.folder/'checkov.stdout.json').write_text(json.dumps({'results':{'failed_checks':raw,'passed_checks':[]}}))

    def test_reference_valid_document_passes(self):
        self.save();self.assertEqual('PASS',verify_case(self.case,self.folder,self.record,self.policy)['status'])

    def test_wrong_feature_assertion_is_not_false_pass(self):
        self.case['expected_checks']=[dict(rule='CKV_AWS_260',resource='aws_security_group_rule.http_ingress',disposition='scored',features={'public_access':'no'})]
        self.save();self.assertEqual('FAIL',verify_case(self.case,self.folder,self.record,self.policy)['status'])

    def test_absence_without_raw_passed_evidence_fails(self):
        self.case['expected_not_failed']=[dict(rule='CKV_AWS_130',resource='aws_subnet.missing')]
        self.save();self.assertEqual('FAIL',verify_case(self.case,self.folder,self.record,self.policy)['status'])

    def test_lost_raw_finding_detected(self):
        self.save(lose_row=True);self.assertEqual('FAIL',verify_case(self.case,self.folder,self.record,self.policy)['status'])

    def test_unexpected_process_error_fails(self):
        self.save();self.record['returncode']=20
        self.assertEqual('FAIL',verify_case(self.case,self.folder,self.record,self.policy)['status'])

    def test_expected_output_rejection_is_pass_and_preserves_file(self):
        self.case.update(expected_gate='ERROR',no_output_error='OUTPUT_ERROR',output_mode='existing')
        self.record.update(returncode=20)
        (self.folder/'stderr.log').write_text('OUTPUT_ERROR: already exists')
        self.assertEqual('PASS',verify_case(self.case,self.folder,self.record,self.policy)['status'])
        self.record['existing_file_preserved']=False
        self.assertEqual('FAIL',verify_case(self.case,self.folder,self.record,self.policy)['status'])

    def test_projection_ignores_only_runtime_noise(self):
        changed=copy.deepcopy(self.doc);changed['created_at_utc']='changed';changed['execution_status']={}
        self.assertEqual(operational_projection(self.doc),operational_projection(changed))
        changed['ranked_supported_findings'][0]['priority_score']=0.0
        self.assertNotEqual(operational_projection(self.doc),operational_projection(changed))


class AggregateRegressionTests(unittest.TestCase):
    def test_collision_sentinel_not_decoded_as_result_json(self):
        from verify_matrix import verify_run
        with tempfile.TemporaryDirectory() as root:
            output=Path(root)
            folder=output/'cases'/'collision';folder.mkdir(parents=True)
            (folder/'result.json').write_text('PRESERVE EXISTING USER FILE')
            result=dict(case_id='collision',status='PASS',actual_gate=None)
            aggregate=verify_run({'cases':[{'id':'collision'}]},[result],output,{'supported_rules':[]})
            self.assertEqual(1,aggregate['status_counts']['PASS'])
            self.assertEqual([],aggregate['covered_rules'])

    def test_checksum_manifest_has_no_self_reference_and_rejects_overwrite(self):
        from run_matrix import write_checksums, digest
        with tempfile.TemporaryDirectory() as root:
            folder=Path(root);(folder/'evidence.json').write_text('{}')
            write_checksums(folder)
            rows=(folder/'SHA256SUMS').read_text().splitlines()
            self.assertEqual([digest(folder/'evidence.json')+'  evidence.json'],rows)
            with self.assertRaises(FileExistsError):write_checksums(folder)

    def test_not_run_reason_survives_subset_report(self):
        from test_report import generate_reports
        with tempfile.TemporaryDirectory() as root:
            output=Path(root)
            (output/'fixture_manifest_snapshot.json').write_text('{"fixtures":{}}')
            matrix={'cases':[{'id':'subset','fixture':'unused','groups':[1]}],
                    'all_supported_rules':['CKV_AWS_260'],'groups':{'1':'subset'}}
            results=[{'case_id':'subset','status':'NOT_RUN','reason':'Not selected by filter'}]
            aggregate={'all_required_criteria_pass':False,'status_counts':{'NOT_RUN':1},
                       'covered_rules':[],'detected_rules':[],'context_profiles_verified':0,
                       'context_invariance_pass':False,'gate_states':[],'unscorable_observed':False}
            generate_reports(matrix,results,output,aggregate,{})
            self.assertIn('Not selected by filter',(output/'reports/case_results.csv').read_text())


if __name__=='__main__':unittest.main()
