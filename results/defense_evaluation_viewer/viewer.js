"use strict";
const data = JSON.parse(document.getElementById("research-data").textContent);
const metrics = {ndcg_at_3:"NDCG@3", ndcg_at_5:"NDCG@5", spearman_priority:"Spearman"};
const tabs = {overview:"Tổng quan", dataset:"Dữ liệu & nhãn", folds:"Cross-validation", ranking:"Mô phỏng xếp hạng",
  statistics:"Thống kê", context:"Thí nghiệm context", provenance:"Provenance"};
const scenarios = Object.keys(data.scenarios);
const methods = Object.keys(data.methods);
const state = {tab:"overview",scenario:scenarios[0],finding:0,method:"M3",metric:"ndcg_at_3",cutoff:3,stat:0,search:""};
const el = id => document.getElementById(id);
const h = value => String(value ?? "").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"})[c]);
const code = value => "<code>"+h(value)+"</code>";
const missing = value => value === null || value === undefined || value === "";
const raw = value => missing(value) ? "—" : h(value);
const decimal = (value,digits=6) => missing(value) ? "—" : Number(value).toFixed(digits);
const signed = value => missing(value) ? "—" : (value>0?"+":"")+decimal(value);
const methodName = m => m+" · "+data.methods[m].name;
const status = pass => '<span class="badge'+(pass?'':' bad')+'">'+(pass?'Khớp':'Sai lệch')+'</span>';
const cell = value => "<td>"+value+"</td>";
const num = value => '<td class="num">'+value+"</td>";
const table = (headers,rows) => '<div class="tablebox"><table><thead><tr>'+
  headers.map(label=>'<th scope="col">'+h(label)+"</th>").join("")+"</tr></thead><tbody>"+
  rows.map(r=>typeof r==="string"?"<tr>"+r+"</tr>":("<tr class=\""+(r.highlight?"focus":"")+"\">"+r.cells+"</tr>")).join("")+"</tbody></table></div>";
const card = (title,body) => '<section class="card"><h2>'+h(title)+"</h2>"+body+"</section>";
const notice = (s,bad=false) => '<p class="notice'+(bad?' warn':'')+'">'+s+"</p>";
const facts = rows => '<dl class="facts">'+rows.map(([k,v])=>"<div><dt>"+h(k)+"</dt><dd>"+v+"</dd></div>").join("")+"</dl>";
const sourceLink = path => '<a href="../../'+h(path.split("/").map(encodeURIComponent).join("/"))+'">'+code(path)+'</a>';
const links = paths => '<details class="sources"><summary>Nguồn artifact</summary><ul class="source-list">'+paths.map(p=>"<li>"+sourceLink(p)+"</li>").join("")+"</ul></details>";
const external = (url,label) => /^https:\/\/phanquan277github\.github\.io\//.test(url)
  ? '<a href="'+h(url)+'" target="_blank" rel="noopener noreferrer">'+h(label)+'</a>' : h(label);
const select = (id,label,items,current,extra="") => '<label class="'+extra+'" for="'+id+'">'+h(label)+
  '<select id="'+id+'">'+items.map(([value,title])=>'<option value="'+h(value)+'"'+(String(value)===String(current)?" selected":"")+">"+h(title)+"</option>").join("")+"</select></label>";
const scenariosField = () => select("scenario","Scenario",scenarios.map(sid=>[sid,sid+" · "+data.scenarios[sid].findings.length+" findings"]),state.scenario);
const contextLabel = x => [x.environment,x.asset_criticality,x.data_sensitivity].map(h).join(" / ");
const section = (id) => state.tab===id;
const group = body => '<div class="stack">'+body+"</div>";

function bar(value, axis, label) {
  const zero = axis[0]===0?0:50;
  const size = Math.min(100,Math.abs(value)*100/(axis[1]-axis[0]));
  const left = value<0?zero-size:zero;
  return '<div class="bartrack" role="img" aria-label="'+h(label)+'"><b style="left:'+zero+
    '%"></b><i class="'+(value<0?"neg":"")+'" style="left:'+left+'%;width:'+size+'%"></i></div>';
}

function overview() {
  const kpis = [["Findings",data.meta.findings],["Scenarios",data.meta.scenarios],["Source families",data.meta.families],["Outer folds",data.meta.folds]];
  const summary = '<div class="kpis">'+kpis.map(([name,v])=>'<div class="kpi"><strong>'+raw(v)+"</strong><span>"+h(name)+"</span></div>").join("")+"</div>";
  const selector = '<div class="controls">'+select("metric","Metric",Object.entries(metrics),state.metric)+"</div>";
  const limits = state.metric==="spearman_priority"?[-1,1]:[0,1];
  const chart = '<div class="chart">'+methods.map(id=>{
    const value=data.methods[id].metrics[state.metric].value;
    return '<div class="barrow"><strong>'+id+"</strong>"+bar(value,limits,methodName(id)+" "+decimal(value))+
      '<span class="barvalue">'+decimal(value)+"</span></div>";
  }).join("")+'</div><div class="barlabels">'+(limits[0]<0?"<span>−1</span><span>0</span>":"<span>0</span>")+"<span>1</span></div>";
  const inputs = notice("M3 là Random Forest chính. M4 là controlled ablation. M5 và A1–A3 là các phân tích mở rộng. Các ô ghi số scenario và family có metric xác định.");
  const rows = methods.map(id=>{
    const m=data.methods[id];
    return cell("<strong>"+id+"</strong> · "+h(m.name))+cell(h(m.role))+
      Object.keys(metrics).map(k=>{
        const v=m.metrics[k];
        return num(decimal(v.value)+"<br><span class=\"micro\">"+v.scenarios+" scenario · "+v.families+" family</span>");
      }).join("")+cell(status(Object.values(m.metrics).every(x=>x.match)))+cell(links(m.sources));
  });
  return summary+group('<div class="grid">'+card("So sánh macro",selector+chart)+
    card("Đọc kết quả",inputs+facts([["Checkov rules",raw(data.meta.rules)],
      ["Metric chính","NDCG@3"],["Đơn vị macro","Scenario, trọng số bằng nhau"],["Tiêu chí suy luận","Holm-adjusted p; so sánh theo family"]]))+
    "</div>"+card("Ma trận phương pháp",table(["Phương pháp","Loại","NDCG@3","NDCG@5","Spearman","Đối chiếu macro","Provenance"],rows)));
}

function dataset() {
  const s = data.scenarios[state.scenario], f = s.findings[state.finding], gt = f.ground_truth;
  const controls = '<div class="controls">'+scenariosField()+select("finding","Finding",s.findings.map((f,i)=>[i,f.check_id+" · "+(f.resource||f.finding_id.slice(0,12))]),state.finding,"wide")+"</div>";
  const finding = facts([["Finding ID",code(f.finding_id)],["Check",code(f.check_id)+" · "+h(f.check_name)],
    ["Tài nguyên",code(f.resource||f.resource_type)],["Vị trí",code(f.source_path)+ " · "+raw(f.line_start)+"–"+raw(f.line_end)],
    ["Severity D-022",raw(f.severity.number)+" · "+h(f.severity.class)],["Policy basis",h(f.severity.basis)],
    ["Severity scanner",raw(f.scanner_severity_raw)],["Business context",code(s.profile)+" · "+contextLabel(s.context)]]);
  const ground = facts([["Human rank",raw(gt.rank)],["Relevance grade",raw(gt.relevance)],
    ["Target học",raw(gt.target)],["Confidence / rubric",raw(gt.confidence)+" / "+raw(gt.rubric)]])+
    '<h3>Giải thích trong annotation</h3><p class="rationale">'+h(gt.rationale)+"</p>";
  const features = table(["Technical feature","Giá trị"],Object.entries(f.features).map(([k,v])=>cell(code(k))+cell(code(v))));
  return group(card("Dữ liệu & Ground Truth",controls+finding)+
    '<div class="grid">'+card("Nhãn đã freeze",ground)+card("Đặc trưng kỹ thuật",features)+"</div>"+
    card("Nguồn đối chiếu",links(data.dataset_sources)));
}

function folds() {
  const foldRows = Object.entries(data.folds).map(([n,f])=>num(n)+
    cell('<div class="wrap">'+f.train.map(code).join("<br>")+"</div>")+num(f.train_findings)+
    cell(f.test.map(code).join("<br>"))+num(f.test_findings)+num(f.test_scenarios)+cell(status(f.overlap.length===0)));
  const oof = methods.filter(m=>data.methods[m].role==="OOF").map(m=>{
    const d=data.methods[m];
    return cell(h(methodName(m)))+num(d.population.rows)+num(d.population.unique)+num(d.population.expected)+
      Object.keys(data.folds).map(n=>num(raw(d.fold_counts[n]))).join("")+cell(status(d.population.complete))+cell(links(d.sources));
  });
  return group(card("Năm family folds",notice("Mỗi held-out family nằm nguyên trong test fold. Viewer đối chiếu family, scenario và fold của từng prediction với benchmark.")+
     table(["Fold","Train families","Train findings","Test families","Test findings","Test scenarios","Family overlap = 0"],foldRows)+links([data.dataset_sources.at(-1)]))+
    card("OOF coverage",table(["Phương pháp","Rows","Unique IDs","Kỳ vọng",...Object.keys(data.folds).map(n=>"Fold "+n),"Đủ population","Nguồn"],oof)));
}

function metricFormula(model, cutoff, size) {
  const d = model.decomposition[cutoff];
  if (!d) return '<p class="notice warn" data-testid="not-eligible">NDCG@'+cutoff+
    " không áp dụng: scenario có "+size+" findings, cần ít nhất "+cutoff+".</p>";
  const calc = notice("Gain = 2<sup>relevance</sup> − 1. Discount tại vị trí r = 1/log₂(r + 1)."+
    " Một nhóm đồng điểm dùng gain trung bình của toàn nhóm, kể cả thành viên nằm ngoài cutoff.");
  const dcg = table(["Điểm thô","Vị trí tính","Vị trí cuối nhóm","Cỡ nhóm","Mean gain","Discount","Đóng góp"],
    d.predicted.map(g=>num(raw(g.score))+num(g.positions.join(", "))+num(g.full_end)+num(g.size)+num(decimal(g.mean_gain))+
      num(g.discounts.map(x=>decimal(x)).join(" + "))+num(decimal(g.contribution))));
  const ideal = table(["Vị trí","Relevance","Gain","Discount","Đóng góp"],d.ideal.map(x=>num(x.position)+num(x.relevance)+
    num(decimal(x.gain))+num(decimal(x.discount))+num(decimal(x.contribution))));
  return calc+facts([["DCG@"+cutoff,decimal(d.dcg,12)],["IDCG@"+cutoff,decimal(d.idcg,12)],
    ["NDCG = DCG / IDCG",decimal(model.metrics["ndcg_at_"+cutoff],12)],["Giá trị lưu",decimal(model.saved_metrics["ndcg_at_"+cutoff],12)]])+
    '<div class="grid"><div><h3>DCG kỳ vọng theo nhóm điểm</h3>'+dcg+"</div><div><h3>IDCG theo relevance giảm dần</h3>"+ideal+"</div></div>";
}

function ranking() {
  const s=data.scenarios[state.scenario], method=data.methods[state.method], model=s.evaluation[state.method];
  const sorted=s.findings.map((f,i)=>({f,i,score:model.scores[i],rank:model.ranks[i]})).sort((a,b)=>b.score-a.score||a.i-b.i);
  const rows=sorted.map(x=>cell(code(x.f.check_id)+"<br><span class=\"micro\">"+h(x.f.resource||x.f.finding_id.slice(0,12))+"</span>")+
    num(x.f.ground_truth.rank)+num(x.f.ground_truth.relevance)+num(raw(x.score))+num(raw(x.rank)));
  const controls = '<div class="controls">'+scenariosField()+select("method","Phương pháp",methods.map(m=>[m,methodName(m)]),state.method)+
    select("cutoff","Cutoff",[[3,"NDCG@3"],[5,"NDCG@5"]],state.cutoff)+
    '<button class="action" id="jump-tie">Ca đồng hạng</button><button class="action" id="jump-short">Ca dưới 5 findings</button></div>';
  const macro = Object.entries(method.metrics).map(([k,x])=>cell(metrics[k])+num(decimal(x.csv_macro,12))+
    num(decimal(x.recomputed,12))+num(decimal(x.value,12))+num(x.scenarios+" / "+data.meta.scenarios)+cell(status(x.match)));
  return group(card("Xếp hạng theo scenario",controls+
    '<p class="micro">Family '+code(s.family)+" · Fold "+s.fold+" · "+code(s.profile)+" · "+contextLabel(s.context)+"</p>"+
    table(["Finding","Human rank","Relevance grade","Điểm dự đoán đầy đủ","Expected rank"],rows)+
    '<p class="micro">Spearman tại scenario: '+(missing(model.metrics.spearman_priority)?"không xác định":decimal(model.metrics.spearman_priority,12))+
    ". Các finding đồng điểm có cùng expected rank."+
    (state.method==="M5"?" Điểm XGBoost là dự đoán thô và có thể nằm ngoài [0, 1].":"")+"</p>")+
    card("Giải thích NDCG theo từng thành phần",metricFormula(model,state.cutoff,s.findings.length))+
    card("Kiểm lại macro của "+state.method,table(["Metric","Macro từ CSV scenario","Tính lại từ scores","Summary gốc","Coverage","Đối chiếu"],macro)+links(method.sources)));
}

function statistics() {
  const row=data.stats[state.stat];
  const name=m=>data.aliases[m]||m;
  const label=x=>x.analysis+" · "+name(x.method_a)+" − "+name(x.method_b)+" · "+metrics[x.metric];
  const selector='<div class="controls">'+select("stat","So sánh",data.stats.map((r,i)=>[i,label(r)]),state.stat,"wide")+"</div>";
  const alpha=data.assumptions.alpha;
  const interpretation=row.holm_adjusted_p<alpha
    ? "Đạt ngưỡng Holm trong họ kiểm định này, dưới giả định của phép kiểm theo family."
    : "Chưa đủ bằng chứng thống kê ở ngưỡng Holm α = "+alpha+". Delta mô tả hướng và độ lớn quan sát được.";
  const stats=facts([["A − B",h(label(row))],["Delta macro",signed(row.delta_macro)],
    ["CI bootstrap 95%",row.bootstrap_percentile_95.map(x=>decimal(x)).join(" đến ")],
    ["Paired scenarios / families",row.eligible_scenarios+" / "+row.represented_families],
    ["Raw p",raw(row.raw_two_sided_p)],["Holm-adjusted p",raw(row.holm_adjusted_p)],
    ["Thắng / hòa / thua",row.wins+" / "+row.ties+" / "+row.losses],["Vai trò",code(row.analysis_role)]]);
  const paired=row.paired.map(x=>cell(code(x.scenario_id))+cell(code(x.family_id))+num(decimal(x.a))+
    num(decimal(x.b))+num(signed(x.delta))+cell(code(x.win_tie_loss||x.reason||"—")));
  return group(card("Thống kê theo cặp",selector+notice(h(interpretation))+stats+
    '<p class="micro">Phép hoán vị dùng một dấu chung mỗi family. CI bootstrap mang tính mô tả. D-033, M5 và ablation dùng các họ Holm riêng.</p>'+links(row.sources))+
    card("Sai khác theo từng scenario",table(["Scenario","Family","A","B","A − B","Kết quả / lý do loại"],paired)));
}

function context() {
  const c=data.context, p=c.p8;
  const p8Rows=c.table.map(r=>({highlight:r.rank_changed,
    cells:cell(code(r.check_id)+"<br><span class=\"micro\">"+h(r.resource)+"</span>")+
      num(raw(r.scores.CTX01.priority_score))+num(r.scores.CTX01.priority_rank_expected)+
      num(raw(r.scores.CTX03.priority_score))+num(r.scores.CTX03.priority_rank_expected)}));
  const sensitivity=Object.entries(c.sensitivity).map(([name,d])=>cell(h(name))+num(d.pairs)+num(d.summary.findings_score_changed)+
    num(d.summary.findings_rank_changed)+num(d.summary.reversed_pairs)+num(d.summary.unique_reversed_pairs)+num(d.summary.events_reversed_pairs));
  const factors=Object.entries(c.factors).map(([k,v])=>cell(code(k))+num(decimal(v.mean_abs_delta))+
    num(decimal(v.max_abs_delta))+num(decimal(v.tie_aware_stability))+num(decimal(v.tau_b_mean)));
  const ablation=data.stats.filter(x=>x.analysis==="Ablation"&&x.metric==="ndcg_at_3").map(x=>
    cell(h(x.method_a+" − "+x.method_b))+num(signed(x.delta_macro))+num(raw(x.holm_adjusted_p)));
  const top = p.top1.CTX01[0].check_id+" → "+p.top1.CTX03[0].check_id;
  const state = '<p class="contextarrow">Top-1 · '+h(top)+'</p><p>'+p.scores_changed+" đổi điểm · "+p.expected_ranks_changed+
    " đổi hạng · "+p.strict_rank_reversal_count+" đảo thứ tự nghiêm ngặt</p>";
  const webLinks = '<p>'+external(p.profiles.CTX01.report_url,"Hosted CTX01")+" · "+
    external(p.profiles.CTX03.report_url,"Hosted CTX03")+"</p>";
  return group(card("P8 Mixed · CTX01 → CTX03",notice("D-038 là model triển khai để quan sát độ nhạy vận hành. Kết quả OOF trên benchmark dùng human labels để đánh giá thứ tự.")+
    state+'<p class="micro">CTX01 '+contextLabel(c.profiles.CTX01)+" · CTX03 "+contextLabel(c.profiles.CTX03)+"</p>"+webLinks+
    table(["Finding","Điểm CTX01","Hạng","Điểm CTX03","Hạng"],p8Rows)+links(c.sources))+
    card("Context Sensitivity",table(["Workload","Cặp context","Finding đổi điểm","Finding đổi hạng","Cặp context có đảo","Cặp finding duy nhất","Lượt đảo"],sensitivity)+
      "<h3>Từng yếu tố, gộp theo các cặp chỉ đổi một thuộc tính</h3>"+table(["Yếu tố","Mean |Δ|","Max |Δ|","Ổn định có xét tie","Kendall τ-b"],factors)+links(c.sources))+
    card("Feature Group Ablation · NDCG@3",table(["So sánh","Delta macro","Holm p"],ablation)+
      links(data.stats.find(x=>x.analysis==="Ablation").sources)));
}

function provenanceRows(filter) {
  return Object.entries(data.pins).filter(([path])=>path.toLowerCase().includes(filter.toLowerCase())).sort(([a],[b])=>a.localeCompare(b))
   .map(([path,row])=>cell(sourceLink(path))+cell(code(row.expected))+cell(code(row.actual||"—"))+cell(status(row.expected===row.actual))+
     cell(row.authorities.map(code).join("<br>")));
}

function provenance() {
  const problems=data.issues.length?'<ul>'+data.issues.map(x=>"<li>"+h(x)+"</li>").join("")+"</ul>":"<p>Mọi đối chiếu trong lần dựng này đều khớp.</p>";
  const pinTable='<div class="controls"><label class="wide" for="source-search">Lọc theo đường dẫn<input type="search" id="source-search" value="'+h(state.search)+'" placeholder="Ví dụ: random_forest"></label></div>'+
    '<div id="source-results">'+table(["Artifact","SHA-256 kỳ vọng","SHA-256 thực tế","Kết quả","Nguồn pin"],provenanceRows(state.search))+"</div>";
  return group(card("Kiểm chứng snapshot",notice("Checksum và metric được đối chiếu khi dựng HTML. Giao diện ngoại tuyến đọc snapshot nhúng. Chạy lại build với --check-only để đối chiếu file hiện tại.")+
    facts([["Artifact có pin SHA-256",raw(Object.keys(data.pins).length)],["Scenario × phương pháp",raw(scenarios.length*methods.length)],
      ["So sánh thống kê",raw(data.stats.length)],["Tolerance số thực",code(data.assumptions.tolerance)]])+problems+
    links(data.dataset_sources))+card("Checksum theo artifact",pinTable));
}

const renderers = {overview,dataset,folds,ranking,statistics,context,provenance};
function bind(id,fn) {
  const node=el(id);
  if (node) node.addEventListener("change",e=>{fn(e.target.value);render();});
}
function render() {
  const nav=el("tabs");
  nav.innerHTML=Object.entries(tabs).map(([id,label])=>'<button type="button" id="tab-'+id+
    '" role="tab" aria-controls="content" aria-selected="'+section(id)+'">'+h(label)+"</button>").join("");
  for (const id of Object.keys(tabs)) el("tab-"+id).onclick=()=>{location.hash=id;};
  el("content").setAttribute("aria-labelledby","tab-"+state.tab);
  el("content").innerHTML=renderers[state.tab]();
  bind("scenario",v=>{state.scenario=v;state.finding=0;});
  bind("finding",v=>state.finding=Number(v));
  bind("method",v=>state.method=v);
  bind("metric",v=>state.metric=v);
  bind("cutoff",v=>state.cutoff=Number(v));
  bind("stat",v=>state.stat=Number(v));
  for (const [name,cutoff] of [["tie",3],["short",5]]) {
    const btn=el("jump-"+name);
    if (btn && data.trials[name]) btn.onclick=()=>{
      Object.assign(state,data.trials[name],{cutoff,finding:0});
      render();
    };
  }
  const search=el("source-search");
  if (search) search.oninput=()=>{
    state.search=search.value;
    el("source-results").innerHTML=table(["Artifact","SHA-256 kỳ vọng","SHA-256 thực tế","Kết quả","Nguồn pin"],provenanceRows(state.search));
  };
}

function route() {
  const id=location.hash.slice(1);
  state.tab=Object.hasOwn(renderers,id)?id:"overview";
  render();
}
const badge=el("integrity-badge");
badge.textContent=data.issues.length ? data.issues.length+" sai lệch integrity" : "Integrity đã đối chiếu";
badge.classList.toggle("bad",data.issues.length>0);
window.addEventListener("hashchange",route);
route();
