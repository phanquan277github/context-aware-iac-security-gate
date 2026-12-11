# M5 XGBoost so với Random Forest — báo cáo khoa học

Trạng thái: **đã triển khai, thực thi và QA; chờ researcher review/acceptance**. Đây là nhánh bổ sung theo yêu cầu mới của trường, không thay các checkpoint đã accepted và không đưa M5 vào Security Gate.

## 1. Tóm tắt kết quả

Hai thuật toán khác nhau được đối chiếu: M3 RandomForestRegressor đã accepted D-030 và M5 XGBRegressor mới. Cùng benchmark 300 findings, 40 scenarios, 10 source families; cùng target, 13 predictors, OHE và năm folds family-separated. Chỉ M5 được huấn luyện trong task này. M3 lấy nguyên OOF predictions/metrics cũ.

M5 mean NDCG@3 = **0.750206229410254**, M3 = **0.726061026196233**; Delta = **0.024145203214020944**. Exact family sign-swap raw p = 0.3515625; Holm-adjusted p = **0.703125**. CI bootstrap mô tả = [-0.019981475826611955, 0.08023975234027217]. Chưa đủ bằng chứng để khẳng định M5 cải thiện NDCG@3 về thống kê; không suy ra hai mô hình tương đương. Không có ngưỡng practical significance được khóa, nên không khẳng định ưu thế thực tiễn từ mức tăng này.

OOF đầy đủ 300/300, không thiếu/trùng/không hữu hạn, family/source overlap = 0. Hai runs cùng cấu hình cho scores và metrics giống nhau tuyệt đối (max absolute difference = 0.0). 1.160 file cũ khớp hash trước/sau. M5 có 32/40 scenarios với score ties; W/T/L NDCG@3 = 7/29/4 là quan hệ metric, không đồng nghĩa 29 scenarios có toàn bộ ranking giống nhau.

## 2. Thiết kế mô hình và lý do so sánh

RF dùng nhiều cây từ bootstrap samples rồi trung bình dự đoán; M3 có 300 cây, max_depth=6, min_samples_split=10, min_samples_leaf=5, max_features=1.0, bootstrap=True, seed=20261006, n_jobs=1. Với max_features=1.0, mọi predictor sau OHE đều được xét ở mỗi split; không mô tả nhầm là dùng sqrt số features. Tham chiếu thuật toán: [scikit-learn ensembles](https://scikit-learn.org/stable/modules/ensemble.html#random-forests-and-other-randomized-tree-ensembles).

XGBoost xây cây tuần tự để bổ sung dự đoán, tối ưu loss có regularization và dùng learning-rate shrinkage. Ở đây dùng **XGBRegressor / reg:squarederror**, không dùng XGBRanker và không thay objective sang rank:ndcg. Đây là hai cơ chế ensemble khác nhau, phù hợp đối chiếu trên tabular categorical/context features đã OHE. Xem [XGBoost boosted trees](https://xgboost.readthedocs.io/en/stable/tutorials/model.html) và [parameter reference](https://xgboost.readthedocs.io/en/stable/parameter.html). Tài liệu web stable hiện là 3.4.2; phiên bản thực thi được giữ nguyên **3.4.1**, tham số thực tế kiểm tra bằng get_params và native booster configs đã lưu.

Cấu hình M5 được khóa trước outer-fold outcomes, không tuning/early stopping/eval_set/feature selection. Số cây cùng 300 không đồng nghĩa capacity tương đương; depth3, min_child_weight5 của boosting không đồng nghĩa RF depth6/leaf5. Đơn vị được so sánh là hai pipeline cấu hình cố định, không phải mọi cấu hình có thể có của hai họ thuật toán.

| Tham số M5 | Giá trị đã khóa |
|---|---|
| objective | reg:squarederror |
| booster | gbtree |
| n_estimators | 300 |
| max_depth | 3 |
| learning_rate | 0.05 |
| min_child_weight | 5 |
| subsample | 1.0 |
| colsample_bytree | 1.0 |
| colsample_bylevel | 1.0 |
| colsample_bynode | 1.0 |
| reg_alpha | 0.0 |
| reg_lambda | 1.0 |
| gamma | 0.0 |
| random_state | 20261006 |
| n_jobs | 1 |
| tree_method | hist |
| device | cpu |
| max_bin | 256 |
| base_score | 0.5 |
| enable_categorical | False |
| validate_parameters | True |
| verbosity | 0 |

## 3. Dataset, target, predictors và preprocessing

Nguồn benchmark: `results/main_benchmark/benchmark_v1.csv`, SHA-256 `17dbbc2ac1b909f580b2b1a8a9f5bbf258f1b3ae5cb241227738a110aedcc29a`. Target: `results/main_annotation/phase4_derived_targets_v1.csv`, SHA-256 `74204c64b2cf4fbda2c130d6afa5ae76248cc6740b075c1ba51f658374c9fbde`. Annotation là AI-assisted, researcher-adjudicated, không phải nhãn khách quan tuyệt đối hoặc ground truth rủi ro ngoài thực tế.

D-019: y = priority_target_norm = (N − human_rank)/(N − 1), trường hợp N=1→1. M5 đọc nguyên target đã freeze, không tính target mới. NDCG dùng relevance_grade: rank1→3, rank2→2, rank3→1, rank4+→0; relevance không được dùng làm target estimator. Labels chỉ đi vào y_train trong fit; test labels dùng chấm điểm sau prediction. X không chứa finding/scenario/family/check IDs, source paths, labels, targets, baseline/OOF scores hoặc fold ID. check_id chỉ tra D-022 severity.

Thứ tự 13 logical predictors chính xác: `environment, asset_criticality, data_sensitivity, internet_exposure, reachability, privilege_impact, resource_role, public_access, wildcard_action, wildcard_resource, encryption_missing, logging_missing, severity_numeric`.

| Predictor | Domain / xử lý |
|---|---|
| environment | dev, prod |
| asset_criticality | low, high |
| data_sensitivity | low, high |
| internet_exposure | yes, no, unknown, not_applicable |
| reachability | internal, internet, unknown, not_applicable |
| privilege_impact | 0, 1, 2, 3, unknown, not_applicable |
| resource_role | identity, primary_data, logging, network, compute, other |
| public_access | yes, no, unknown, not_applicable |
| wildcard_action | yes, no, unknown, not_applicable |
| wildcard_resource | yes, no, unknown, not_applicable |
| encryption_missing | yes, no, unknown, not_applicable |
| logging_missing | yes, no, unknown, not_applicable |
| severity_numeric | D-022 check_id lookup; integer 1..4; numeric passthrough |

ColumnTransformer: categorical transformer trước, OneHotEncoder(categories=explicit frozen arrays, drop=None, handle_unknown="error", sparse_output=False, dtype=float); severity_numeric numeric passthrough; remainder="drop". Có 47 encoded columns (46 one-hot + severity), tên/thứ tự lưu trong fold_provenance.json và training_feature_importance.csv. unknown, not_applicable, no và privilege "0" tách biệt; missing/ngoài domain hard-fail, không impute/scale/target encode. Mỗi encoder chỉ fit outer-train; domains là schema đã freeze từ trước, không học trên test.

Finding ID là join key canonical; annotation/targets dùng (scenario_id,finding_id), context dùng Phase-4 scenario_id. features_v1.csv có 369 rows nhưng chỉ đọc để đối chiếu 300 findings của benchmark; scenario_id của features là source namespace, không thay Phase-4 scenario_id.

## 4. OOF protocol và thực thi

Manifest D-021: `results/main_benchmark/family_fold_manifest_v1.csv`, SHA-256 `b426135b519add4ec80b339cab77ce191c5506d39e7932b043b9dddaf1b9788a`. Giữ nguyên fold IDs và thứ tự benchmark rows. Mỗi finding có đúng một prediction từ model không thấy source family của nó. Kiểm tra disjoint family/scenario/artifact/source_scenario/source_path. Rule semantics vẫn có thể lặp qua families; family-safe không chứng minh unseen-rule generalization.

| Fold | Train findings | Test findings | Train families | Held-out families | Test scenarios |
|---|---|---|---|---|---|
| 1 | 210 | 90 | 9 | complex-aws-tf-010 | 4 |
| 2 | 248 | 52 | 8 | complex-aws-tf-006, complex-aws-tf-008 | 4 |
| 3 | 245 | 55 | 8 | aws-tf-004, complex-aws-tf-001 | 9 |
| 4 | 250 | 50 | 8 | aws-tf-003, aws-tf-005 | 14 |
| 5 | 247 | 53 | 7 | aws-tf-010, complex-aws-tf-002, complex-aws-tf-007 | 9 |

Năm fits/run, không full-data fit. Run_01 exit 0, wall time CLI 2.036394356000528 giây; run_02 exit 0, 2.0069486050015257 giây. Tổng thời gian fit+predict nội bộ 5 folds run_01 = 0.45495130700146547 giây. Không dùng các thời gian này để so sánh tốc độ với RF vì task không chạy lại RF và không có benchmark thời gian đối xứng. Tổng task có 10 real M5 fits (5 lần chính + 5 lần reproduction), RF fits=0. Mỗi fold có native booster UBJ, actual config JSON, train/test identities và encoded schema. Đây là scientific outer-fold models, không phải deployment package.

Runtime: `{"python": "3.12.3", "numpy": "2.5.3", "pandas": "3.0.5", "scikit_learn": "1.9.1", "xgboost": "3.4.1", "joblib": "1.6.0"}`. Không cài package hoặc thay môi trường. `environment_manifest.json` lưu git revision/status đầu task; execution_metadata.json lưu trạng thái tại từng run. Working tree có thay đổi từ các checkpoint trước, được giữ nguyên.

## 5. Ranking metrics và bảng năm phương pháp

Primary NDCG@3: N>=3; secondary NDCG@5: N>=5. Gain=2^relevance−1, expected DCG trên toàn tie group, kể cả tie cắt qua k. Không phá tie bằng ID. Spearman giữa raw score và −human_rank, score ties dùng average ranks, constant prediction→undefined/NA, không gán0. Aggregate là mean scenarios đủ điều kiện, không mean của fold means. Các fold/family means chỉ là diagnostics.

| Method / cấu hình | Thuật toán / features | NDCG@3 | NDCG@5 | Spearman | n/fam (3;5;rho) |
|---|---|---|---|---|---|
| M1 | Severity lookup / severity | 0.6868145556231458 | 0.7119061638257226 | 0.5987812719294657 | 40/10; 20/7; 24/7 |
| M2 | Công thức cố định / severity+context | 0.5674927576748485 | 0.6276728003899732 | -0.21578478505322668 | 40/10; 20/7; 40/10 |
| M3 | RF / severity+context | 0.726061026196233 | 0.6737746053377667 | 0.547934783535613 | 40/10; 20/7; 40/10 |
| M4 | RF ablation / context | 0.7568859420745636 | 0.7052402127279682 | 0.5811435909397475 | 40/10; 20/7; 40/10 |
| M5 | XGBRegressor / severity+context | 0.750206229410254 | 0.7140123641244194 | 0.6129464012055973 | 40/10; 20/7; 40/10 |

M1–M4 copy trực tiếp frozen summary JSON; không rerun baseline/RF. M1 Spearman chỉ 24 scenarios/7 families, nên không so mean Spearman đó với M5 như cùng population. Riêng cặp M3/M5: NDCG@3=40/10, NDCG@5=20/7, Spearman=40/10 ở cả hai. Artifact cũ có chênh lệch last-bit khi tổng hợp lại từ CSV; bảng giữ nguyên summary accepted, paired effects dùng scenario CSV và math.fsum.

![NDCG@3 năm phương pháp](figures/ndcg3_methods.png)

## 6. Phân tích thống kê M5 − M3

Đây là extension thống kê mới, độc lập identity với D-033, đã khóa trước khi xem M5 outcomes. Cả ba metrics nằm trong **một Holm family mới m=3**; NDCG@3 primary, hai metrics còn lại exploratory. Không thêm M5-vs-M1 tests hoặc per-rule/per-family p-values. Cấu hình cũ M1–M4 đã được biết trước; không gọi toàn bộ nghiên cứu là fully preregistered, không tuyên bố kiểm soát lỗi chung cho mọi checkpoint lịch sử.

Paired effect = M5−accepted M3 theo scenario. Permutation/sign-swap hai phía: một sign cho cả family, liệt kê đầy đủ 2^K assignments, test statistic là scenario-macro trên các paired eligible scenarios. K=10→1024 cho NDCG@3/Spearman; K=7→128 cho NDCG@5. So cực trị abs(T)>=abs(T_obs)−1e-12. Giả định sign-symmetry/exchangeability ở family; đây không phải randomized causal experiment.

Bootstrap whole-family sampling có hoàn lại, full cluster duplication, 10.000 replicates, seed20261007 reset từng metric, percentile 2.5/97.5, method="linear". CI chỉ mô tả uncertainty, không multiplicity-adjusted decision rule. W/T/L tolerance1e-12 chỉ phân loại, không zero-out effect. Adjusted p kiểm soát family mới có ba tests theo giả định protocol; không điều chỉnh lại D-033.

| Metric | M3 paired mean | M5 paired mean | Delta M5−M3 | Median | W/T/L | raw p | Holm p | CI bootstrap mô tả 95% |
|---|---|---|---|---|---|---|---|---|
| ndcg_at_3 | 0.726061026196233 | 0.750206229410254 | 0.024145203214020944 | 0.0 | 7/29/4 | 0.3515625 | 0.703125 | [-0.019981475826611955, 0.08023975234027217] |
| ndcg_at_5 | 0.6737746053377667 | 0.7140123641244194 | 0.04023775878665277 | 0.0 | 6/11/3 | 0.5 | 0.703125 | [-0.024302924453545777, 0.16841714413536973] |
| spearman_priority | 0.547934783535613 | 0.6129464012055973 | 0.06501161766998434 | 0.0 | 10/25/5 | 0.177734375 | 0.533203125 | [-0.016308681453595472, 0.1641254724885807] |

Không metric nào reject ở alpha0.05 sau Holm. CI không chứng minh equivalence hoặc practical superiority. K nhỏ, families có số scenarios không đều và training sets OOF chồng lấp: inferential assumptions và power đều là giới hạn. Mục tiêu là báo cáo trung thực hai fixed algorithms, không chọn winner từ p-value.

## 7. Family heterogeneity và scenario ảnh hưởng

| Family | Scenarios | M3 NDCG@3 | M5 NDCG@3 | Delta | W/T/L |
|---|---|---|---|---|---|
| aws-tf-003 | 6 | 0.9214141324404689 | 0.9476094216269794 | 0.026195289186510356 | 1/5/0 |
| aws-tf-004 | 7 | 0.7695430554644523 | 0.8075661439453808 | 0.03802308848092844 | 1/6/0 |
| aws-tf-005 | 8 | 0.8448989905399664 | 0.8116287881191541 | -0.033270202420812384 | 0/7/1 |
| aws-tf-010 | 5 | 0.9110303091836783 | 0.9700067381944477 | 0.05897642901076938 | 2/3/0 |
| complex-aws-tf-001 | 2 | 0.2619360287521273 | 0.5990740799496929 | 0.33713805119756557 | 1/1/0 |
| complex-aws-tf-002 | 3 | 0.671313130031178 | 0.7629966421839643 | 0.09168351215278618 | 1/2/0 |
| complex-aws-tf-006 | 3 | 0.3869865299567727 | 0.26841189507156893 | -0.11857463488520374 | 1/1/1 |
| complex-aws-tf-007 | 1 | 1.0 | 0.9467676761267002 | -0.05323232387329979 | 0/0/1 |
| complex-aws-tf-008 | 1 | 0.47020199776783905 | 0.47020199776783905 | 0.0 | 0/1/0 |
| complex-aws-tf-010 | 4 | 0.41095958987031816 | 0.4043055493861557 | -0.006654040484162481 | 0/3/1 |

Có 5 family mean dương, 4 âm, 1 bằng0. Các family chỉ có 1–2 scenarios vẫn được liệt kê như diagnostic fixed families, có denominator và không suy luận cho quần thể rule/family. Sparse suppression ở các pooled context/rule/feature groups không được dùng để xóa family bất lợi.

complex-aws-tf-001 có Delta trung bình 0.33713805119756557 trên 2 scenarios; một case S030 tạo phần tăng lớn. Scenario tăng lớn nhất **P4V1-S030**: 0.1512457903911558→0.825521892786287, Delta=0.6742761023951311, đóng góp vào mean40=0.01685690255987828. Scenario giảm lớn nhất **P4V1-S028**: 0.868181808567169→0.2661616193664992, Delta=-0.6020201892006698, đóng góp=-0.015050504730016744. Không loại hai case này, không retune. `scenario_macro_contributions.csv` liệt kê toàn bộ40 contributions, không chọn case thuận lợi.

![Paired deltas tất cả scenarios](figures/paired_delta_ndcg3.png)

![Mỗi source family](figures/family_ndcg3.png)

## 8. Rule/type/feature error diagnostics

rank_displacement = expected_predicted_rank−human_rank; expected rank =1+G+(M−1)/2. Dương: bị xếp thấp hơn human rank; âm: bị đẩy cao hơn. `mean_absolute_displacement_change` = mean(|M5 residual|−|M3 residual|), âm là giảm lỗi rank tuyệt đối trong nhóm. Đây là ordinal diagnostic phụ thuộc scenario size, không phải calibration residual của raw scores và không thay metric chính.

| check_id | Findings/scenarios/families | Sparse | Displacement M3 | Displacement M5 | Thay đổi |displacement| |
|---|---|---|---|---|---|
| CKV2_AWS_11 | 43/36/8 | False | 0.11627906976744186 | 0.11627906976744186 | 0.0 |
| CKV2_AWS_6 | 12/7/3 | False | 7.5 | 5.166666666666667 | -1.6666666666666667 |
| CKV_AWS_117 | 5/5/2 | False | -1.6 | 0.0 | -1.2 |
| CKV_AWS_130 | 76/31/7 | False | -1.4736842105263157 | -2.0657894736842106 | 0.4473684210526316 |
| CKV_AWS_145 | 12/7/5 | False | 0.3333333333333333 | 0.16666666666666666 | 0.0 |
| CKV_AWS_260 | 21/14/3 | False | -3.7142857142857144 | -3.6666666666666665 | -0.19047619047619047 |
| CKV_AWS_290 | 16/10/5 | False | 0.5 | -0.25 | -0.25 |
| CKV_AWS_355 | 19/10/5 | False | 3.1578947368421053 | 4.0 | 0.42105263157894735 |
| CKV_AWS_38 | 15/11/3 | False | -0.5333333333333333 | -0.4 | -0.13333333333333333 |
| CKV_AWS_382 | 81/34/8 | False | 0.48148148148148145 | 1.2222222222222223 | 0.09876543209876543 |

Đã báo cáo mọi rule có mặt, không điều chỉnh theo kết quả. Ví dụ CKV2_AWS_6 giảm displacement tuyệt đối trung bình, trong khi CKV_AWS_130 và CKV_AWS_355 tăng lỗi tuyệt đối. Các nhận xét chỉ mô tả nhóm với denominators; không có rule-specific test hay model. check_id/resource_role có thể proxy cùng semantic type, không phải independent causes. Bảng tất cả technical feature states, severity groups, resource roles và sparse flags nằm trong finding_group_diagnostics.csv. Nhóm sparse giữ counts và blank numeric summaries; không drop vì kết quả xấu.

Threshold pooled finding groups: findings>=5, scenarios>=3, families>=2; pooled scenario groups: scenarios>=3, families>=2. Số finding groups sparse = 4/54; scenario groups sparse = 0/14. Không suy diễn từ empty/sparse cells.

## 9. Context profiles và business-context behavior

| Slice | Giá trị | Scenarios/families/findings | Sparse | M3 NDCG@3 | M5 NDCG@3 | Delta |
|---|---|---|---|---|---|---|
| context_profile_id | CTX01 | 5/5/27 | False | 0.7888484879251726 | 0.7782020231505126 | -0.010646464774659959 |
| context_profile_id | CTX02 | 5/5/53 | False | 0.7493030304953232 | 0.7493030304953232 | 0.0 |
| context_profile_id | CTX03 | 5/5/30 | False | 0.5718619509176571 | 0.6519629603776906 | 0.08010100946003347 |
| context_profile_id | CTX04 | 5/5/40 | False | 0.7109427620110552 | 0.7705117854946153 | 0.05956902348356006 |
| context_profile_id | CTX05 | 5/5/37 | False | 0.6941279467261909 | 0.7085791293650832 | 0.014451182638892269 |
| context_profile_id | CTX06 | 5/5/47 | False | 0.7294040399553567 | 0.7240808075680267 | -0.005323232387329985 |
| context_profile_id | CTX07 | 5/5/38 | False | 0.7764242397321406 | 0.7764242397321406 | 0.0 |
| context_profile_id | CTX08 | 5/5/28 | False | 0.7875757518069681 | 0.8425858590986397 | 0.0550101072916717 |
| environment | dev | 20/9/150 | False | 0.705239057837302 | 0.7374949498795355 | 0.03225589204223339 |
| environment | prod | 20/8/150 | False | 0.746882994555164 | 0.7629175089409725 | 0.016034514385808496 |
| asset_criticality | high | 20/9/136 | False | 0.7117011761169553 | 0.7603712111757716 | 0.048670035058816306 |
| asset_criticality | low | 20/9/164 | False | 0.7404208762755109 | 0.7400412476447364 | -0.0003796286307744187 |
| data_sensitivity | high | 20/7/168 | False | 0.7443063960671759 | 0.7716203706641512 | 0.027313974596975443 |
| data_sensitivity | low | 20/10/132 | False | 0.7078156563252903 | 0.7287920881563568 | 0.020976431831066445 |

Không có slice-specific p-values, không chọn context tốt nhất. Các slice chồng lấp và business context là controlled assignment. Không thể suy ra causal effect của prod/criticality/sensitivity. CTX01–CTX08 mỗi profile 5 scenarios, 5 families, số findings không đều. M5 không thắng đồng nhất trên mọi context/family.

## 10. Training-only feature-use diagnostics

Mỗi booster dùng total_gain và split count của training trees, ghi đủ47 encoded fields (unused=0) trong cả5 outer fits. Tổng hợp lại13 logical predictors chỉ để quan sát model có dùng kênh đó hay không. Không dùng test labels để tạo importance, không fit thêm model, không chạy SHAP/PDP/permutation importance.

| Logical predictor | Tổng total_gain (5 fits) | Số splits | Fits có split | Mean fold gain fraction |
|---|---|---|---|---|
| environment | 16.367580771446228 | 790 | 5 | 0.019059875204795122 |
| asset_criticality | 32.561588287353516 | 930 | 5 | 0.03781417531937679 |
| data_sensitivity | 16.018404483795166 | 726 | 5 | 0.018438151820983815 |
| internet_exposure | 31.615025136619806 | 535 | 5 | 0.038587752561176476 |
| reachability | 38.593645960092545 | 725 | 5 | 0.04494946078497945 |
| privilege_impact | 30.21342372894287 | 926 | 5 | 0.035244762858877406 |
| resource_role | 50.30540671385825 | 893 | 5 | 0.05786411235012364 |
| public_access | 15.845617513172328 | 221 | 5 | 0.018626402500771737 |
| wildcard_action | 12.84314171038568 | 487 | 5 | 0.015054694447209051 |
| wildcard_resource | 0.0 | 0 | 0 | 0.0 |
| encryption_missing | 47.291345953941345 | 283 | 5 | 0.05659712022594131 |
| logging_missing | 375.30244064331055 | 318 | 5 | 0.4425074559052037 |
| severity_numeric | 185.29653978347778 | 435 | 5 | 0.21525603602056145 |

environment, asset_criticality và data_sensitivity đều có split trong cả5 fits: không có dấu hiệu model bỏ hẳn business context trong cấu hình này. Điều đó không chứng minh context cải thiện OOF ranking hoặc là causal contribution. wildcard_resource có zero splits trong cả5 fits; không kết luận kênh đó vô dụng vì predictors/one-hot states tương quan và có proxy/rule overlap. total_gain không phải independent effect, không dùng so sánh trực tiếp với RF importance hoặc retune features.

Raw M5 score range = [-0.027458300814032555, 1.1683608293533325], có 8 scores<0 và 6>1. Đây là output không ràng buộc của squared-error regressor, không bị clipping/normalizing sau predict. Target nằm [0,1] không bảo đảm boosting prediction bị chặn trong [0,1]. Score chỉ dùng order trong scenario; không phải probability/CVSS/absolute risk. Score range không tự chứng minh model instability; repeat-run scores giống hệt, còn độ ổn định dưới dữ liệu/seed mới chưa được kiểm định.

## 11. Case selection đã khóa và kết quả bất lợi

Rule trước kết quả: fifth-smallest/fifth-largest NDCG@3 Delta, giữ toàn bộ boundary ties. Thực tế chỉ 4 Delta âm, nên fifth-smallest=0.0; bottom set có **33 scenarios** (4 giảm +29 bằng), top set có **5**, union **38**. Không thu hẹp thành5 bằng ID hoặc bỏ ties sau khi xem kết quả. Đây là hạn chế về độ gọn của policy, không phải lỗi metric. Hai scenarios còn lại không thuộc extreme set vẫn ở toàn bộ OOF/statistical/diagnostic tables.

| Scenario | Family | M3 | M5 | Delta | Membership |
|---|---|---|---|---|---|
| P4V1-S001 | aws-tf-005 | 0.9860606099064656 | 0.9860606099064656 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S002 | complex-aws-tf-010 | 0.868181808567169 | 0.868181808567169 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S003 | aws-tf-010 | 0.9860606099064656 | 0.9860606099064656 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S004 | aws-tf-003 | 1.0 | 1.0 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S005 | aws-tf-005 | 0.9860606099064656 | 0.7198989905399665 | -0.26616161936649907 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S006 | aws-tf-010 | 0.9860606099064656 | 0.9860606099064656 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S007 | aws-tf-003 | 0.8428282648809379 | 0.8428282648809379 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S008 | aws-tf-004 | 0.7198989905399665 | 0.7198989905399665 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S009 | complex-aws-tf-010 | 0.08681818085671691 | 0.08681818085671691 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S010 | aws-tf-005 | 0.7198989905399665 | 0.7198989905399665 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S011 | aws-tf-010 | 0.7452525342261976 | 0.9057912513463763 | 0.16053871712017864 | top5_M5_minus_M3_including_boundary_ties |
| P4V1-S012 | aws-tf-005 | 0.9860606099064656 | 0.9860606099064656 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S013 | aws-tf-004 | 0.7452525342261976 | 0.7452525342261976 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S014 | complex-aws-tf-002 | 0.9049495058460971 | 0.9049495058460971 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S015 | complex-aws-tf-002 | 0.6298989693877386 | 0.9049495058460971 | 0.27505053645835853 | top5_M5_minus_M3_including_boundary_ties |
| P4V1-S016 | aws-tf-005 | 0.9214141324404689 | 0.9214141324404689 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S018 | aws-tf-010 | 0.9860606099064656 | 0.9860606099064656 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S019 | complex-aws-tf-006 | 0.09759259376771635 | 0.09759259376771635 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S020 | aws-tf-003 | 0.8428282648809379 | 0.8428282648809379 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S021 | complex-aws-tf-007 | 1.0 | 0.9467676761267002 | -0.05323232387329979 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S022 | complex-aws-tf-008 | 0.47020199776783905 | 0.47020199776783905 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S023 | aws-tf-003 | 1.0 | 1.0 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S024 | aws-tf-003 | 1.0 | 1.0 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S025 | aws-tf-004 | 0.9258585909863987 | 0.9258585909863987 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S027 | aws-tf-005 | 0.7198989905399665 | 0.7198989905399665 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S028 | complex-aws-tf-006 | 0.868181808567169 | 0.2661616193664992 | -0.6020201892006698 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S029 | aws-tf-005 | 0.7198989905399665 | 0.7198989905399665 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S030 | complex-aws-tf-001 | 0.1512457903911558 | 0.825521892786287 | 0.6742761023951311 | top5_M5_minus_M3_including_boundary_ties |
| P4V1-S031 | aws-tf-004 | 0.7452525342261976 | 0.7452525342261976 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S032 | complex-aws-tf-010 | 0.08681818085671691 | 0.06020201892006699 | -0.026616161936649924 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S033 | aws-tf-004 | 0.7452525342261976 | 0.7452525342261976 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S034 | complex-aws-tf-002 | 0.47909091485969846 | 0.47909091485969846 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S035 | complex-aws-tf-001 | 0.3726262671130988 | 0.3726262671130988 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S036 | aws-tf-004 | 0.7198989905399665 | 0.9860606099064656 | 0.26616161936649907 | top5_M5_minus_M3_including_boundary_ties |
| P4V1-S037 | complex-aws-tf-006 | 0.1951851875354327 | 0.44148147208049127 | 0.24629628454505856 | top5_M5_minus_M3_including_boundary_ties |
| P4V1-S038 | complex-aws-tf-010 | 0.6020201892006699 | 0.6020201892006699 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S039 | aws-tf-004 | 0.7853872135062423 | 0.7853872135062423 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |
| P4V1-S040 | aws-tf-005 | 0.7198989905399665 | 0.7198989905399665 | 0.0 | bottom5_M5_minus_M3_including_boundary_ties |

Case set chỉ định sự chọn tự động và số liệu; không sửa rationale/labels, không dùng đọc case để tìm trọng số hoặc cấu hình đẹp hơn. Mọi suy đoán cơ chế lỗi đều phải đánh dấu giả thuyết giải thích, chưa phải root cause được chứng minh.

## 12. Thảo luận khoa học và quyết định deployment

1. **M5 cao hơn M3 về mean NDCG@3?** Có, trong benchmark này; Delta=0.024145203214020944.
2. **Khác biệt đáng tin cậy theo formal test?** Chưa đủ bằng chứng sau Holm3 (p=0.703125); không suy ra equivalence.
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

| Artifact run_01 | SHA-256 |
|---|---|
| m5_oof_scores.csv | c4f8f0dbf347d200671f072964675a618d7cae4d34d1841cf6f433348f35697a |
| m5_scenario_metrics.csv | 7071fd21643ac0f0be562124fe668a91611271cbebd54a2927419dc11dfa780a |
| m3_m5_paired_comparison.csv | f5a522d0fb87296d6ed345b0659e197156c44a34792f859a45784b530946bbe3 |
| statistical_summary.json | b157dbea95fd603e0a10920236ff4a3776da2d6342f9defbbb8afa160557278f |
| artifacts.sha256 | 20e61ccd38e748ef69e15094afc3e79fe34fea19ebffbfe4d3e1d422e8280d15 |

**Giải thích ngắn trước hội đồng:** “Em dùng Random Forest và XGBoost vì đây là hai cơ chế ensemble khác nhau cho cùng dữ liệu tabular. RF trung bình cây bootstrap, XGBoost cộng các cây boosting tuần tự. Em giữ nguyên target, features, preprocessing và family folds để so sánh. XGBoost đạt NDCG@3 0.750206229410254 so với RF 0.726061026196233, tăng mô tả 0.024145203214020944. Nhưng adjusted p=0.703125, nên chưa đủ bằng chứng khẳng định XGBoost tốt hơn về thống kê. Em giữ cả các case thua và không đổi deployment RF. Đây là kết quả so sánh hai algorithms có thể tái lập, không phải bằng chứng ưu thế phổ quát.”
