"""Xuất báo cáo/biểu đồ từ kết quả đã lưu và QA; không huấn luyện hoặc chọn cấu hình."""
import csv
import json
import math
from collections import Counter,defaultdict
from pathlib import Path
from . import core,verify


def table(headers,rows):
    return '\n'.join(['| '+' | '.join(headers)+' |','|'+'|'.join('---' for _ in headers)+'|']+
                     ['| '+' | '.join(str(x) if x is not None else 'NA' for x in row)+' |' for row in rows])


def write(path,text):
    with path.open('x',encoding='utf-8') as f:f.write(text.rstrip()+'\n')


def main():
    base=core.OUTPUT_ROOT;run=base/'run_01';out=base/'review_package'
    if out.exists():raise FileExistsError(out)
    qa=core.read_json(base/'qa_reproduction.json');assert qa['status']=='PASS'
    structural=core.read_json(base/'qa_postrun_structural.json');assert structural['status']=='PASS'
    c=core.config();core.verify_sources(c);core.verify_protocol()
    summary=core.read_json(run/'m5_summary.json');stats=core.read_json(run/'statistical_summary.json')['analyses']
    matrix=core.read_csv(run/'comparison_matrix.csv');families=core.read_csv(run/'m3_m5_family_metrics.csv')
    family3=[r for r in families if r['metric']=='ndcg_at_3']
    paired=core.read_csv(run/'m3_m5_paired_comparison.csv');primary=[r for r in paired if r['metric']=='ndcg_at_3']
    cases=core.read_csv(run/'fixed_extreme_scenarios.csv');folds=core.read_json(run/'fold_provenance.json')
    groups=core.read_csv(run/'finding_group_diagnostics.csv');context=core.read_csv(run/'scenario_group_diagnostics.csv')
    importance=core.read_csv(run/'training_feature_importance.csv');logical=[]
    foldtotals={f:math.fsum(float(r['total_gain']) for r in importance if int(r['evaluation_fold'])==f) for f in range(1,6)}
    for field in c['predictors']:
        g=[r for r in importance if r['logical_feature']==field]
        logical.append(dict(logical_feature=field,total_gain_sum=math.fsum(float(r['total_gain']) for r in g),
            split_count_sum=sum(int(float(r['split_count'])) for r in g),
            folds_with_split=len({r['evaluation_fold'] for r in g if float(r['split_count'])>0}),
            mean_fold_total_gain_fraction=math.fsum(math.fsum(float(r['total_gain']) for r in g if int(r['evaluation_fold'])==f)/foldtotals[f] for f in range(1,6))/5,
            interpretation='training diagnostic only; correlated features; no causal contribution'))
    scores=core.read_csv(run/'m5_oof_scores.csv')
    nlow=sum(float(r['m5_score'])<0 for r in scores);nhigh=sum(float(r['m5_score'])>1 for r in scores)
    changed=Counter('win' if float(r['delta_macro'])>1e-12 else 'loss' if float(r['delta_macro'])<-1e-12 else 'tie' for r in family3)
    sorted_primary=sorted(primary,key=lambda r:(float(r['paired_difference']),r['scenario_id']))
    worst,best=sorted_primary[0],sorted_primary[-1]
    scenario_metrics=core.read_csv(run/'m5_scenario_metrics.csv')
    scenario_ties=sum(r['has_score_ties']=='True' for r in scenario_metrics)
    fit_total=sum(f['fit_seconds'] for f in folds)
    exe1=core.read_json(base/'execution_records/run_01_execution.json');exe2=core.read_json(base/'execution_records/run_02_execution.json')
    def mat(method,metric):return next(r for r in matrix if r['method']==method and r['metric']==metric)
    matrix_table=table(['Method / cấu hình','Thuật toán / features','NDCG@3','NDCG@5','Spearman','n/fam (3;5;rho)'],[
        [m,{'M1':'Severity lookup / severity','M2':'Công thức cố định / severity+context','M3':'RF / severity+context','M4':'RF ablation / context','M5':'XGBRegressor / severity+context'}[m],
         *[mat(m,k)['macro_mean'] for k in core.METRICS],
         '; '.join(mat(m,k)['eligible_scenarios']+'/'+mat(m,k)['eligible_families'] for k in core.METRICS)] for m in ['M1','M2','M3','M4','M5']])
    stats_table=table(['Metric','M3 paired mean','M5 paired mean','Delta M5−M3','Median','W/T/L','raw p','Holm p','CI bootstrap mô tả 95%'],[
        [m,s['m3_paired_mean'],s['m5_paired_mean'],s['delta_macro'],s['median_delta'],f"{s['wins']}/{s['ties']}/{s['losses']}",s['raw_p'],s['holm_p'],s['bootstrap_95_ci']] for m,s in stats.items()])
    family_table=table(['Family','Scenarios','M3 NDCG@3','M5 NDCG@3','Delta','W/T/L'],[
        [r['family_id'],r['scenarios'],r['m3_macro'],r['m5_macro'],r['delta_macro'],f"{r['wins']}/{r['ties']}/{r['losses']}"] for r in family3])
    rule_table=table(['check_id','Findings/scenarios/families','Sparse','Displacement M3','Displacement M5','Thay đổi |displacement|'],[
        [r['group_value'],f"{r['findings']}/{r['scenarios']}/{r['families']}",r['sparse_group'],r['m3_mean_rank_displacement'],r['m5_mean_rank_displacement'],r['mean_absolute_displacement_change']] for r in groups if r['group_field']=='check_id'])
    context_table=table(['Slice','Giá trị','Scenarios/families/findings','Sparse','M3 NDCG@3','M5 NDCG@3','Delta'],[
        [r['group_field'],r['group_value'],f"{r['scenarios']}/{r['families']}/{r['findings']}",r['sparse_group'],r['m3_ndcg3_macro'],r['m5_ndcg3_macro'],r['delta_macro']] for r in context])
    importance_table=table(['Logical predictor','Tổng total_gain (5 fits)','Số splits','Fits có split','Mean fold gain fraction'],[
        [r['logical_feature'],r['total_gain_sum'],r['split_count_sum'],r['folds_with_split'],r['mean_fold_total_gain_fraction']] for r in logical])
    domain_table=table(['Predictor','Domain / xử lý'],[[k,', '.join(v)] for k,v in c['category_domains'].items()]+[['severity_numeric','D-022 check_id lookup; integer 1..4; numeric passthrough']])
    fold_table=table(['Fold','Train findings','Test findings','Train families','Held-out families','Test scenarios'],[
        [f['evaluation_fold'],f['train_rows'],f['test_rows'],len(f['train_families']),', '.join(f['test_families']),len(f['test_scenarios'])] for f in folds])
    parameter_table=table(['Tham số M5','Giá trị đã khóa'],[[k,v] for k,v in c['xgboost_parameters'].items()])
    hash_table=table(['Artifact run_01','SHA-256'],[[name,core.sha(run/name)] for name in ['m5_oof_scores.csv','m5_scenario_metrics.csv','m3_m5_paired_comparison.csv','statistical_summary.json','artifacts.sha256']])
    cases_table=table(['Scenario','Family','M3','M5','Delta','Membership'],[[r['scenario_id'],r['family_id'],r['m3_ndcg3'],r['m5_ndcg3'],r['delta'],r['selection_tags']] for r in cases])
    out.mkdir()
    (out/'figures').mkdir()
    core.dump_csv(out/'training_feature_importance_logical.csv',logical)
    contributions=[dict(scenario_id=r['scenario_id'],family_id=r['family_id'],delta=float(r['paired_difference']),
        contribution_to_scenario_macro=float(r['paired_difference'])/40) for r in primary]
    core.dump_csv(out/'scenario_macro_contributions.csv',contributions)
    report=f'''# M5 XGBoost so với Random Forest — báo cáo khoa học

Trạng thái: **đã triển khai, thực thi và QA; chờ researcher review/acceptance**. Đây là nhánh bổ sung theo yêu cầu mới của trường, không thay các checkpoint đã accepted và không đưa M5 vào Security Gate.

## 1. Tóm tắt kết quả

Hai thuật toán khác nhau được đối chiếu: M3 RandomForestRegressor đã accepted D-030 và M5 XGBRegressor mới. Cùng benchmark 300 findings, 40 scenarios, 10 source families; cùng target, 13 predictors, OHE và năm folds family-separated. Chỉ M5 được huấn luyện trong task này. M3 lấy nguyên OOF predictions/metrics cũ.

M5 mean NDCG@3 = **{stats['ndcg_at_3']['m5_paired_mean']}**, M3 = **{stats['ndcg_at_3']['m3_paired_mean']}**; Delta = **{stats['ndcg_at_3']['delta_macro']}**. Exact family sign-swap raw p = {stats['ndcg_at_3']['raw_p']}; Holm-adjusted p = **{stats['ndcg_at_3']['holm_p']}**. CI bootstrap mô tả = {stats['ndcg_at_3']['bootstrap_95_ci']}. Chưa đủ bằng chứng để khẳng định M5 cải thiện NDCG@3 về thống kê; không suy ra hai mô hình tương đương. Không có ngưỡng practical significance được khóa, nên không khẳng định ưu thế thực tiễn từ mức tăng này.

OOF đầy đủ 300/300, không thiếu/trùng/không hữu hạn, family/source overlap = 0. Hai runs cùng cấu hình cho scores và metrics giống nhau tuyệt đối (max absolute difference = 0.0). 1.160 file cũ khớp hash trước/sau. M5 có {scenario_ties}/40 scenarios với score ties; W/T/L NDCG@3 = 7/29/4 là quan hệ metric, không đồng nghĩa 29 scenarios có toàn bộ ranking giống nhau.

## 2. Thiết kế mô hình và lý do so sánh

RF dùng nhiều cây từ bootstrap samples rồi trung bình dự đoán; M3 có 300 cây, max_depth=6, min_samples_split=10, min_samples_leaf=5, max_features=1.0, bootstrap=True, seed=20261006, n_jobs=1. Với max_features=1.0, mọi predictor sau OHE đều được xét ở mỗi split; không mô tả nhầm là dùng sqrt số features. Tham chiếu thuật toán: [scikit-learn ensembles](https://scikit-learn.org/stable/modules/ensemble.html#random-forests-and-other-randomized-tree-ensembles).

XGBoost xây cây tuần tự để bổ sung dự đoán, tối ưu loss có regularization và dùng learning-rate shrinkage. Ở đây dùng **XGBRegressor / reg:squarederror**, không dùng XGBRanker và không thay objective sang rank:ndcg. Đây là hai cơ chế ensemble khác nhau, phù hợp đối chiếu trên tabular categorical/context features đã OHE. Xem [XGBoost boosted trees](https://xgboost.readthedocs.io/en/stable/tutorials/model.html) và [parameter reference](https://xgboost.readthedocs.io/en/stable/parameter.html). Tài liệu web stable hiện là 3.4.2; phiên bản thực thi được giữ nguyên **3.4.1**, tham số thực tế kiểm tra bằng get_params và native booster configs đã lưu.

Cấu hình M5 được khóa trước outer-fold outcomes, không tuning/early stopping/eval_set/feature selection. Số cây cùng 300 không đồng nghĩa capacity tương đương; depth3, min_child_weight5 của boosting không đồng nghĩa RF depth6/leaf5. Đơn vị được so sánh là hai pipeline cấu hình cố định, không phải mọi cấu hình có thể có của hai họ thuật toán.

{parameter_table}

## 3. Dataset, target, predictors và preprocessing

Nguồn benchmark: `results/main_benchmark/benchmark_v1.csv`, SHA-256 `{c['frozen_sources_sha256'][c['benchmark_path']]}`. Target: `results/main_annotation/phase4_derived_targets_v1.csv`, SHA-256 `{c['frozen_sources_sha256'][c['target_path']]}`. Annotation là AI-assisted, researcher-adjudicated, không phải nhãn khách quan tuyệt đối hoặc ground truth rủi ro ngoài thực tế.

D-019: y = priority_target_norm = (N − human_rank)/(N − 1), trường hợp N=1→1. M5 đọc nguyên target đã freeze, không tính target mới. NDCG dùng relevance_grade: rank1→3, rank2→2, rank3→1, rank4+→0; relevance không được dùng làm target estimator. Labels chỉ đi vào y_train trong fit; test labels dùng chấm điểm sau prediction. X không chứa finding/scenario/family/check IDs, source paths, labels, targets, baseline/OOF scores hoặc fold ID. check_id chỉ tra D-022 severity.

Thứ tự 13 logical predictors chính xác: `{', '.join(c['predictors'])}`.

{domain_table}

ColumnTransformer: categorical transformer trước, OneHotEncoder(categories=explicit frozen arrays, drop=None, handle_unknown="error", sparse_output=False, dtype=float); severity_numeric numeric passthrough; remainder="drop". Có 47 encoded columns (46 one-hot + severity), tên/thứ tự lưu trong fold_provenance.json và training_feature_importance.csv. unknown, not_applicable, no và privilege "0" tách biệt; missing/ngoài domain hard-fail, không impute/scale/target encode. Mỗi encoder chỉ fit outer-train; domains là schema đã freeze từ trước, không học trên test.

Finding ID là join key canonical; annotation/targets dùng (scenario_id,finding_id), context dùng Phase-4 scenario_id. features_v1.csv có 369 rows nhưng chỉ đọc để đối chiếu 300 findings của benchmark; scenario_id của features là source namespace, không thay Phase-4 scenario_id.

## 4. OOF protocol và thực thi

Manifest D-021: `results/main_benchmark/family_fold_manifest_v1.csv`, SHA-256 `{c['frozen_sources_sha256']['results/main_benchmark/family_fold_manifest_v1.csv']}`. Giữ nguyên fold IDs và thứ tự benchmark rows. Mỗi finding có đúng một prediction từ model không thấy source family của nó. Kiểm tra disjoint family/scenario/artifact/source_scenario/source_path. Rule semantics vẫn có thể lặp qua families; family-safe không chứng minh unseen-rule generalization.

{fold_table}

Năm fits/run, không full-data fit. Run_01 exit {exe1['exit_code']}, wall time CLI {exe1['elapsed_seconds']} giây; run_02 exit {exe2['exit_code']}, {exe2['elapsed_seconds']} giây. Tổng thời gian fit+predict nội bộ 5 folds run_01 = {fit_total} giây. Không dùng các thời gian này để so sánh tốc độ với RF vì task không chạy lại RF và không có benchmark thời gian đối xứng. Tổng task có 10 real M5 fits (5 lần chính + 5 lần reproduction), RF fits=0. Mỗi fold có native booster UBJ, actual config JSON, train/test identities và encoded schema. Đây là scientific outer-fold models, không phải deployment package.

Runtime: `{json.dumps(c['runtime_versions'])}`. Không cài package hoặc thay môi trường. `environment_manifest.json` lưu git revision/status đầu task; execution_metadata.json lưu trạng thái tại từng run. Working tree có thay đổi từ các checkpoint trước, được giữ nguyên.

## 5. Ranking metrics và bảng năm phương pháp

Primary NDCG@3: N>=3; secondary NDCG@5: N>=5. Gain=2^relevance−1, expected DCG trên toàn tie group, kể cả tie cắt qua k. Không phá tie bằng ID. Spearman giữa raw score và −human_rank, score ties dùng average ranks, constant prediction→undefined/NA, không gán0. Aggregate là mean scenarios đủ điều kiện, không mean của fold means. Các fold/family means chỉ là diagnostics.

{matrix_table}

M1–M4 copy trực tiếp frozen summary JSON; không rerun baseline/RF. M1 Spearman chỉ 24 scenarios/7 families, nên không so mean Spearman đó với M5 như cùng population. Riêng cặp M3/M5: NDCG@3=40/10, NDCG@5=20/7, Spearman=40/10 ở cả hai. Artifact cũ có chênh lệch last-bit khi tổng hợp lại từ CSV; bảng giữ nguyên summary accepted, paired effects dùng scenario CSV và math.fsum.

![NDCG@3 năm phương pháp](figures/ndcg3_methods.png)

## 6. Phân tích thống kê M5 − M3

Đây là extension thống kê mới, độc lập identity với D-033, đã khóa trước khi xem M5 outcomes. Cả ba metrics nằm trong **một Holm family mới m=3**; NDCG@3 primary, hai metrics còn lại exploratory. Không thêm M5-vs-M1 tests hoặc per-rule/per-family p-values. Cấu hình cũ M1–M4 đã được biết trước; không gọi toàn bộ nghiên cứu là fully preregistered, không tuyên bố kiểm soát lỗi chung cho mọi checkpoint lịch sử.

Paired effect = M5−accepted M3 theo scenario. Permutation/sign-swap hai phía: một sign cho cả family, liệt kê đầy đủ 2^K assignments, test statistic là scenario-macro trên các paired eligible scenarios. K=10→1024 cho NDCG@3/Spearman; K=7→128 cho NDCG@5. So cực trị abs(T)>=abs(T_obs)−1e-12. Giả định sign-symmetry/exchangeability ở family; đây không phải randomized causal experiment.

Bootstrap whole-family sampling có hoàn lại, full cluster duplication, 10.000 replicates, seed20261007 reset từng metric, percentile 2.5/97.5, method="linear". CI chỉ mô tả uncertainty, không multiplicity-adjusted decision rule. W/T/L tolerance1e-12 chỉ phân loại, không zero-out effect. Adjusted p kiểm soát family mới có ba tests theo giả định protocol; không điều chỉnh lại D-033.

{stats_table}

Không metric nào reject ở alpha0.05 sau Holm. CI không chứng minh equivalence hoặc practical superiority. K nhỏ, families có số scenarios không đều và training sets OOF chồng lấp: inferential assumptions và power đều là giới hạn. Mục tiêu là báo cáo trung thực hai fixed algorithms, không chọn winner từ p-value.

## 7. Family heterogeneity và scenario ảnh hưởng

{family_table}

Có {changed['win']} family mean dương, {changed['loss']} âm, {changed['tie']} bằng0. Các family chỉ có 1–2 scenarios vẫn được liệt kê như diagnostic fixed families, có denominator và không suy luận cho quần thể rule/family. Sparse suppression ở các pooled context/rule/feature groups không được dùng để xóa family bất lợi.

complex-aws-tf-001 có Delta trung bình {next(r['delta_macro'] for r in family3 if r['family_id']=='complex-aws-tf-001')} trên 2 scenarios; một case S030 tạo phần tăng lớn. Scenario tăng lớn nhất **{best['scenario_id']}**: {best['value_b']}→{best['value_a']}, Delta={best['paired_difference']}, đóng góp vào mean40={float(best['paired_difference'])/40}. Scenario giảm lớn nhất **{worst['scenario_id']}**: {worst['value_b']}→{worst['value_a']}, Delta={worst['paired_difference']}, đóng góp={float(worst['paired_difference'])/40}. Không loại hai case này, không retune. `scenario_macro_contributions.csv` liệt kê toàn bộ40 contributions, không chọn case thuận lợi.

![Paired deltas tất cả scenarios](figures/paired_delta_ndcg3.png)

![Mỗi source family](figures/family_ndcg3.png)

## 8. Rule/type/feature error diagnostics

rank_displacement = expected_predicted_rank−human_rank; expected rank =1+G+(M−1)/2. Dương: bị xếp thấp hơn human rank; âm: bị đẩy cao hơn. `mean_absolute_displacement_change` = mean(|M5 residual|−|M3 residual|), âm là giảm lỗi rank tuyệt đối trong nhóm. Đây là ordinal diagnostic phụ thuộc scenario size, không phải calibration residual của raw scores và không thay metric chính.

{rule_table}

Đã báo cáo mọi rule có mặt, không điều chỉnh theo kết quả. Ví dụ CKV2_AWS_6 giảm displacement tuyệt đối trung bình, trong khi CKV_AWS_130 và CKV_AWS_355 tăng lỗi tuyệt đối. Các nhận xét chỉ mô tả nhóm với denominators; không có rule-specific test hay model. check_id/resource_role có thể proxy cùng semantic type, không phải independent causes. Bảng tất cả technical feature states, severity groups, resource roles và sparse flags nằm trong finding_group_diagnostics.csv. Nhóm sparse giữ counts và blank numeric summaries; không drop vì kết quả xấu.

Threshold pooled finding groups: findings>=5, scenarios>=3, families>=2; pooled scenario groups: scenarios>=3, families>=2. Số finding groups sparse = {sum(r['sparse_group']=='True' for r in groups)}/{len(groups)}; scenario groups sparse = {sum(r['sparse_group']=='True' for r in context)}/{len(context)}. Không suy diễn từ empty/sparse cells.

## 9. Context profiles và business-context behavior

{context_table}

Không có slice-specific p-values, không chọn context tốt nhất. Các slice chồng lấp và business context là controlled assignment. Không thể suy ra causal effect của prod/criticality/sensitivity. CTX01–CTX08 mỗi profile 5 scenarios, 5 families, số findings không đều. M5 không thắng đồng nhất trên mọi context/family.

## 10. Training-only feature-use diagnostics

Mỗi booster dùng total_gain và split count của training trees, ghi đủ47 encoded fields (unused=0) trong cả5 outer fits. Tổng hợp lại13 logical predictors chỉ để quan sát model có dùng kênh đó hay không. Không dùng test labels để tạo importance, không fit thêm model, không chạy SHAP/PDP/permutation importance.

{importance_table}

environment, asset_criticality và data_sensitivity đều có split trong cả5 fits: không có dấu hiệu model bỏ hẳn business context trong cấu hình này. Điều đó không chứng minh context cải thiện OOF ranking hoặc là causal contribution. wildcard_resource có zero splits trong cả5 fits; không kết luận kênh đó vô dụng vì predictors/one-hot states tương quan và có proxy/rule overlap. total_gain không phải independent effect, không dùng so sánh trực tiếp với RF importance hoặc retune features.

Raw M5 score range = [{summary['score_min']}, {summary['score_max']}], có {nlow} scores<0 và {nhigh}>1. Đây là output không ràng buộc của squared-error regressor, không bị clipping/normalizing sau predict. Target nằm [0,1] không bảo đảm boosting prediction bị chặn trong [0,1]. Score chỉ dùng order trong scenario; không phải probability/CVSS/absolute risk. Score range không tự chứng minh model instability; repeat-run scores giống hệt, còn độ ổn định dưới dữ liệu/seed mới chưa được kiểm định.

## 11. Case selection đã khóa và kết quả bất lợi

Rule trước kết quả: fifth-smallest/fifth-largest NDCG@3 Delta, giữ toàn bộ boundary ties. Thực tế chỉ 4 Delta âm, nên fifth-smallest=0.0; bottom set có **33 scenarios** (4 giảm +29 bằng), top set có **5**, union **38**. Không thu hẹp thành5 bằng ID hoặc bỏ ties sau khi xem kết quả. Đây là hạn chế về độ gọn của policy, không phải lỗi metric. Hai scenarios còn lại không thuộc extreme set vẫn ở toàn bộ OOF/statistical/diagnostic tables.

{cases_table}

Case set chỉ định sự chọn tự động và số liệu; không sửa rationale/labels, không dùng đọc case để tìm trọng số hoặc cấu hình đẹp hơn. Mọi suy đoán cơ chế lỗi đều phải đánh dấu giả thuyết giải thích, chưa phải root cause được chứng minh.

## 12. Thảo luận khoa học và quyết định deployment

1. **M5 cao hơn M3 về mean NDCG@3?** Có, trong benchmark này; Delta={stats['ndcg_at_3']['delta_macro']}.
2. **Khác biệt đáng tin cậy theo formal test?** Chưa đủ bằng chứng sau Holm3 (p={stats['ndcg_at_3']['holm_p']}); không suy ra equivalence.
3. **Nếu chưa significant, đóng góp là gì?** Đã thực thi hai algorithms khác nhau dưới cùng frozen inputs/folds/metrics, ghi nhận cả tăng và giảm cùng uncertainty; kết quả vẫn là evidence khoa học hợp lệ.
4. **Có tập trung theo families/cases?** Có dị biệt; một case S030 tạo đóng góp dương lớn, S028 tạo đóng góp âm lớn. Không khẳng định mức tăng nhất quán ngoài benchmark.
5. **Complexity có tương xứng?** Hai cấu hình cố định có regularization/capacity khác nhau, không có tuning benchmark hay cost study đối xứng. Chưa đủ evidence để tuyên bố XGBoost tối ưu hơn về độ phức tạp/tốc độ.
6. **Có cơ sở đổi deployment RF?** Task này không cung cấp adjusted statistical support hoặc operational validation để thay D-038. Giữ accepted RF; không load/predict/retrain deployment model, không sửa CLI.
7. **Cần nói gì trước hội đồng?** Phân biệt observed improvement, inference bất định, practical value chưa có threshold, và external generalization chưa được chứng minh. Hai algorithms đáp ứng yêu cầu triển khai, không buộc chọn winner.

D-033 giữ nguyên RQ2/RQ3/end-to-end inference lịch sử; D-036 giữ nguyên Phase-7 interpretation. M5 là extension mới chờ review, không sửa ngược các quyết định đó và không biến ablation M4 thành primary. Không có test M5-vs-M1 nên không tuyên bố thắng severity statistically.

## 13. Threats to validity

- Chỉ300 findings/40 scenarios/10 source families (NDCG@5 chỉ7 families); family-level power thấp và bootstrap tail có thể không ổn định. Không coi300 findings là300 independent units.
- Family scenarios không đều, metric scenario-macro trong khi fit loss weighting theo finding như M3; families lớn có trọng lượng training khác. Folds cùng manifest giúp so sánh công bằng trong thiết kế, không bảo đảm độc lập hoàn toàn các errors do training overlap.
- Benchmark controlled, nguồn GenAI/artifact inclusion có selection bias; chỉ10 Checkov rules, AWS Terraform. Rule semantics lặp giữa families, chưa unseen-rule/unseen-deployment generalization.
- AI-assisted researcher-adjudicated ranks có chủ quan; human_rank còn là thứ tự forced. Relevance rank3/4 cutoff và9 weak/forced D-018 cases giữ nguyên trong main40; không tạo sensitivity M5 mới hậu nghiệm.
- Context controlled assignment, không phải đo lường causal business impact trong production. Feature representation có correlation, rule/type proxies và hạn chế resolution.
- Chỉ một cấu hình và seed đã chọn trước outcomes M5, chưa đánh giá hyperparameter/seed sensitivity. So sánh hai fixed pipelines, không kết luận RF/XGB universally superior.
- Historical M1–M4 outcomes đã thấy trước addendum. Holm3 chỉ family extension mới, không joint error guarantee cho chuỗi nghiên cứu bổ sung. Exact sign enumeration chỉ exact trong giả định sign-symmetry/exchangeability, không làm quan sát thành randomized trial.
- Feature gain training có bias/correlation, không causal explanation. Grouped displacement phụ thuộc scenario size, không independent rule effect. Không tạo scientific metrics từ P8 synthetic/demo.
- Reproduction xác nhận deterministic trong runtime/máy hiện tại; không bảo đảm byte-identical across library versions/architectures. Timestamp/runtime reports không được yêu cầu giống hệt.

## 14. Reproducibility, integrity và hướng dẫn bảo vệ

Verifier độc lập không gọi frozen metric/statistic helpers: tính expected DCG theo tie groups, Spearman bằng centered average ranks, family sign matrix, vectorized cluster bootstrap và Holm riêng. Đã đối chiếu240 metric cells (M5 và saved M3),600 expected-rank cells,3 statistical comparisons,30 family/metric rows và headers/identities/checksums. Supplemental QA đối chiếu14 context groups,15 comparison cells,5 native boosters,47 encoded names/fold và case boundary tags. Mismatch=0.

`qa_run_01.json`, `qa_reproduction.json`, `qa_postrun_structural.json` đều PASS; researcher acceptance vẫn pending. Run_01 và run_02 mỗi bộ27 hashed artifacts, không có failed run. Tests synthetic23/23 PASS trước real run, default CLI guard exit2, output-exists guard chặn trước fit. `.venv` không thay đổi, không commit/push/stage. Xem M5_REPRODUCTION_RUNBOOK.md và final_repository_qa.json để biết lệnh và integrity cuối.

{hash_table}

**Giải thích ngắn trước hội đồng:** “Em dùng Random Forest và XGBoost vì đây là hai cơ chế ensemble khác nhau cho cùng dữ liệu tabular. RF trung bình cây bootstrap, XGBoost cộng các cây boosting tuần tự. Em giữ nguyên target, features, preprocessing và family folds để so sánh. XGBoost đạt NDCG@3 {stats['ndcg_at_3']['m5_paired_mean']} so với RF {stats['ndcg_at_3']['m3_paired_mean']}, tăng mô tả {stats['ndcg_at_3']['delta_macro']}. Nhưng adjusted p={stats['ndcg_at_3']['holm_p']}, nên chưa đủ bằng chứng khẳng định XGBoost tốt hơn về thống kê. Em giữ cả các case thua và không đổi deployment RF. Đây là kết quả so sánh hai algorithms có thể tái lập, không phải bằng chứng ưu thế phổ quát.”
'''
    write(out/'M5_XGBOOST_VS_RANDOM_FOREST_REPORT.md',report)
    defense=f'''# M5 — bảng và lời trình bày cho hội đồng

Trạng thái: QA PASS, chờ researcher acceptance. Hai thuật toán là RF và gradient-boosted XGBoost, không tính RF context-only là thuật toán thứ hai.

{table(['Metric','M3 RF','M5 XGB','Delta','Holm p'],[[m,s['m3_paired_mean'],s['m5_paired_mean'],s['delta_macro'],s['holm_p']] for m,s in stats.items()])}

Benchmark300 findings,40 scenarios,10 families; cùng5folds và13predictors→47encoded. Mỗi finding đúng1prediction held-out-family. Main NDCG@3 population40/10, NDCG@5 20/7, Spearman40/10 cho cặp M3/M5. Hai runs cùng seed cho max difference0.0;0family leakage,0duplicate/missing/nonfinite OOF.

RF trung bình300cây bootstrap; XGB cộng300cây boosting, depth3, learning_rate0.05, squared-error objective. Không tuning bằng test folds, không train lại RF. Đây là cấu hình cố định, không equal-capacity contest hoặc tìm thuật toán tốt nhất trong mọi tình huống.

**Lời nói 60–90 giây:** Em bổ sung XGBRegressor để đáp ứng yêu cầu hai thuật toán ML khác nhau. Em giữ benchmark, target, features, preprocessing và family folds của RF. Kết quả XGB có NDCG@3 cao hơn mô tả,0.750206so với0.726061. Delta0.024145nhưng family-aware Holm p0.703125, nên em chưa khẳng định ưu thế thống kê hoặc equivalence. Trong40scenarios có7tăng,29bằng metric và4giảm; S030 tăng nhiều và S028 giảm nhiều. Kết quả chỉ thuộc benchmark kiểm soát với10families. Em không thay accepted deployment RF hoặc diễn giải score là xác suất rủi ro.

**Nếu hỏi vì sao chưa đổi deployment:** Chưa có adjusted statistical support và operational validation cho M5. Task không tạo full-data M5 deployment model.

**Nếu hỏi context có ích không:** Ba business-context predictors có split trong cả5M5fits, nhưng feature importance training không chứng minh causal value hoặc cải thiện ngoài mẫu. D-033/D-036 tiếp tục authoritative cho kết luận cũ.

**Không nói:** “XGBoost thắng significant”, “p lớn chứng minh bằng nhau”, “context gây tăng/giảm rủi ro”, “mô hình đã được xác nhận cho unseen rules”.

Báo cáo đầy đủ: M5_XGBOOST_VS_RANDOM_FOREST_REPORT.md; machine-readable authority: ../run_01/statistical_summary.json; toàn bộ scores/diagnostics giữ nguyên để review.
'''
    write(out/'M5_DEFENSE_SUMMARY.md',defense)
    runbook='''# M5 reproduction runbook

Chạy từ repository bằng môi trường hiện có, không install/update dependency. Python3.12.3, NumPy2.5.3, pandas3.0.5, sklearn1.9.1, XGBoost3.4.1, joblib1.6.0. Nếu khác version, preflight từ chối; cần thẩm định môi trường, không tự đổi config đã khóa.

```bash
cd ~/projects/context-aware-iac-security-gate
.venv/bin/python -B -m unittest scripts.test_evaluate_xgboost_v1 -q
sha256sum -c experiments/m5_xgboost_v1/protocol.sha256
.venv/bin/python -B scripts/evaluate_xgboost_v1.py --preflight
```

Preflight chỉ structural/hash checks, không fit. Mặc định thiếu --preflight/--run-real sẽ exit2. Không --force. Đầu vào duy nhất để train là frozen benchmark300rows; labels/features/context/manifest read-only xác minh identity. Old evaluators không được chạy lại.

Hai lần chính run_01/run_02 đã tồn tại, không chạy lại vào đó. Muốn tái lập dùng tên thư mục mới dưới extension root, ví dụ:

```bash
.venv/bin/python -B scripts/evaluate_xgboost_v1.py --run-real \
  --output results/main_ml_extensions/m5_xgboost_v1/reproduction_new_01
.venv/bin/python -B -m experiments.m5_xgboost_v1.verify \
  --run results/main_ml_extensions/m5_xgboost_v1/reproduction_new_01 \
  --compare results/main_ml_extensions/m5_xgboost_v1/run_01 \
  --output /tmp/m5_reproduction_new_01_qa.json
```

Đó là5fit M5mới với cấu hình cũ, không RFfit. Output đã tồn tại bị từ chối trước fit; không xóa partial artifacts. Không chỉnh tham số sau khi xem scores. Trên máy/môi trường khác phải ghi lại mọi khác biệt và chỉ kết luận tái lập khi verifier PASS.

OOF, metrics và M3/M5 comparison được tạo trong cùng runner: không có standalone step đọc tùy ý score rồi tùy chọn test. Chỉ paired M5−acceptedM3 cho3metrics đã khóa. Muốn **xác minh comparison hiện có không retrain**, chạy:

```bash
.venv/bin/python -B -m experiments.m5_xgboost_v1.verify \
  --run results/main_ml_extensions/m5_xgboost_v1/run_01
.venv/bin/python -B -m experiments.m5_xgboost_v1.verify \
  --run results/main_ml_extensions/m5_xgboost_v1/run_02 \
  --compare results/main_ml_extensions/m5_xgboost_v1/run_01
(cd results/main_ml_extensions/m5_xgboost_v1/run_01 && sha256sum -c artifacts.sha256)
(cd results/main_ml_extensions/m5_xgboost_v1/run_02 && sha256sum -c artifacts.sha256)
git diff --check
```

Verifier tính lại metric/statistics từ saved rows độc lập, không fit/predict. Supplemental QA đọc native M5boosters để inspect schema/importance, không acceptedD038predict:

```bash
.venv/bin/python -B -m experiments.m5_xgboost_v1.postrun_checks \
  --run results/main_ml_extensions/m5_xgboost_v1/run_01 \
  --output /tmp/m5_supplemental_fresh_qa.json
```

Các path /tmp JSON cũng dùng exclusive creation; chọn tên mới nếu có rồi, không --force. protocol.sha256 được tạo sau23synthetic tests, trước realM5outcomes; pre_run_validation.json ghi nhận realfits=0 tại thời điểm khóa. Additional postrun/report code không thay frozen runner/config/protocol; final_package.sha256 khóa cả package hoàn chỉnh.

Xem kết quả:

```bash
cat results/main_ml_extensions/m5_xgboost_v1/run_01/m5_summary.json
cat results/main_ml_extensions/m5_xgboost_v1/run_01/statistical_summary.json
less results/main_ml_extensions/m5_xgboost_v1/review_package/M5_XGBOOST_VS_RANDOM_FOREST_REPORT.md
less results/main_ml_extensions/m5_xgboost_v1/review_package/M5_DEFENSE_SUMMARY.md
```

Đường dẫn dữ liệu quan trọng: m5_oof_scores.csv (300), m5_scenario_metrics.csv (40), m5_fold_metrics.csv (5), m3_m5_family_metrics.csv (30family×metric rows), m3_m5_paired_comparison.csv (120 bao gồm20excludedNDCG@5), comparison_matrix.csv (15method×metric), finding_diagnostics.csv (300), finding_group_diagnostics.csv, scenario_group_diagnostics.csv, training_feature_importance.csv (235), fold_provenance.json. Native XGB outer-fold UBJ chỉ phục vụ audit; OHE schema được lưu và có thể dựng lại từ fixed categories, không phải deployment pipeline joblib và không được đưa vào runtime.

Scientific boundary: D-030/D-033/D-036 và accepted D-038/D-040/P8 giữ nguyên. Kết quả M5 pending researcher review, không acceptance metadata. Không dùng P8fixtures để đánh giá khoa học; không đưa XGBoost vào gate.
'''
    write(out/'M5_REPRODUCTION_RUNBOOK.md',runbook)
    # Standard scientific plots, derived only from saved CSVs; no inference/error bars invented.
    import matplotlib
    matplotlib.use('Agg')
    import matplotlib.pyplot as plt
    import numpy as np
    methods=['M1','M2','M3','M4','M5']
    fig,ax=plt.subplots(figsize=(8,4));values=[float(mat(m,'ndcg_at_3')['macro_mean']) for m in methods]
    ax.bar(methods,values,color=['#85929e','#ca6f1e','#2471a3','#7d3c98','#148f77'])
    ax.set_ylim(0,1);ax.set_ylabel('Scenario-macro NDCG@3');ax.set_title('40 scenarios / 10 families — descriptive means')
    for i,value in enumerate(values):ax.text(i,value+.012,f'{value:.6f}',ha='center')
    fig.tight_layout();fig.savefig(out/'figures/ndcg3_methods.png',dpi=180);plt.close(fig)
    fig,ax=plt.subplots(figsize=(12,4));ds=[float(r['paired_difference']) for r in primary]
    ax.bar(range(40),ds,color=['#148f77' if d>0 else '#b03a2e' if d<0 else '#85929e' for d in ds]);ax.axhline(0,color='black',lw=.6)
    ax.set_xticks(range(40),[r['scenario_id'].replace('P4V1-','') for r in primary],rotation=90,fontsize=7)
    ax.set_ylabel('M5 − accepted M3 NDCG@3');ax.set_title('All 40 paired scenarios; no cases removed')
    fig.tight_layout();fig.savefig(out/'figures/paired_delta_ndcg3.png',dpi=180);plt.close(fig)
    fig,ax=plt.subplots(figsize=(11,5));idx=np.arange(10)
    ax.bar(idx-.18,[float(r['m3_macro']) for r in family3],width=.36,label='M3 accepted RF')
    ax.bar(idx+.18,[float(r['m5_macro']) for r in family3],width=.36,label='M5 XGB')
    ax.set_xticks(idx,[r['family_id']+' (n='+r['scenarios']+')' for r in family3],rotation=35,ha='right',fontsize=8)
    ax.set_ylim(0,1.05);ax.set_ylabel('Within-family scenario-macro NDCG@3');ax.legend()
    ax.set_title('All 10 source families — no per-family significance tests')
    fig.tight_layout();fig.savefig(out/'figures/family_ndcg3.png',dpi=180);plt.close(fig)
    core.checksum_directory(out)
    print(json.dumps(dict(report=str(out/'M5_XGBOOST_VS_RANDOM_FOREST_REPORT.md'),defense=str(out/'M5_DEFENSE_SUMMARY.md'),runbook=str(out/'M5_REPRODUCTION_RUNBOOK.md'),figures=3,logical_importance_rows=len(logical),status='reports_created_pending_researcher_review'),indent=2))
if __name__=='__main__':main()
