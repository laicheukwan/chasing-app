#!/usr/bin/env python3
"""CHASING-RES-008-W1 任務 1：新版身份夾具 fixtures-v2.json 驗證腳本（Layer 1，離線）。

驗證對象：prototype/fixtures/fixtures-v2.json（16 案，v3 規則）。
回歸對照：prototype/fixtures/fixtures.json（14 案，凍結舊版；只比 verdict，
沿用 RES-007 判讀標準）。

與 RES-007 不同之處：本輪 expected_failed_rules 為 v3 編號，作字面比對
（基礎編號，實跑規則的 [..] 後綴只作定位用）；任一案 verdict 或觸發規則集合
與預期不符即為失敗。

另做兩項保全檢查：
- 舊版凍結檢查：fixtures.json 的 SHA-256 須與 R07-04 §7.1 實測值一致。
- dataset 同一性檢查：FX-01～FX-14 的 dataset 須與舊版逐字相同（deep equal），
  證明新版只改文字與預期規則、未竄改測試資料；FX-15／FX-16 為新增案。

驗證邏輯重用 prototype/validate-res007.py 的 validate_artist_dataset（v3 規則），
以 importlib 載入，不複製規則實作、不改舊腳本。

只做唯讀校驗，不寫入、不改檔（--log 除外，寫入測試日誌）。
用法：python3 validate-res008-fx11.py [--log prototype/test-log-res008-fx11.md]
退出碼 0 為全部通過，1 為有失敗。
"""
import hashlib
import importlib.util
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).parent
V1_PATH = HERE / "fixtures" / "fixtures.json"
V2_PATH = HERE / "fixtures" / "fixtures-v2.json"
V1_SHA256 = "83e028e23305be84b317fcaf7b790777f3f86612f41b1f0bd4cf314c74cd84cb"

_spec = importlib.util.spec_from_file_location("validate_res007", HERE / "validate-res007.py")
_mod = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_mod)
validate_artist_dataset = _mod.validate_artist_dataset


def base_rules(failed):
    """實跑失敗規則去後綴、去重、排序：R-assoc-target-exists[crew.members] → R-assoc-target-exists。"""
    return sorted({re.sub(r"\[.*\]$", "", r) for r, _ in failed})


def run_cases(doc, *, literal_rules):
    """逐案執行；回傳 (lines, n_ok, n_total)。literal_rules=True 時比對觸發規則集合。"""
    lines, ok = [], 0
    for case in doc["cases"]:
        c = validate_artist_dataset(case["dataset"], case["case_id"])
        actual = "PASS" if not c.failures() else "FAIL"
        expected = case["expected"]
        act_rules = base_rules(c.failures())
        exp_rules = sorted(case.get("expected_failed_rules") or [])
        verdict_ok = actual == expected
        rules_ok = (act_rules == exp_rules) if literal_rules else True
        good = verdict_ok and rules_ok
        ok += 1 if good else 0
        lines.append(f"### {case['case_id']} {case['title']}")
        lines.append(f"- 預期 verdict：{expected}；實跑 verdict：{actual}；"
                     f"{'一致 ✅' if verdict_ok else '不一致 ❌'}")
        if literal_rules:
            lines.append(f"- 預期觸發規則（v3）：{exp_rules or ['—']}")
            lines.append(f"- 實跑觸發規則（v3，基礎編號）：{act_rules or ['—']}")
            lines.append(f"- 規則集合：{'一致 ✅' if rules_ok else '不一致 ❌'}")
        else:
            lines.append(f"- 預期觸發規則（v2 編號，夾具原文）：{exp_rules or ['—']}")
            lines.append(f"- 實跑觸發規則（v3，基礎編號）：{act_rules or ['—']}")
        if not good:
            lines.append(f"- 失敗明細：{c.failures()}")
        elif act_rules and expected == "FAIL":
            lines.append("- 備註：預期 FAIL 的負向測試，實跑亦 FAIL，verdict 一致。")
    return lines, ok, len(doc["cases"])


def main():
    log_path = None
    if "--log" in sys.argv:
        log_path = Path(sys.argv[sys.argv.index("--log") + 1])
    out = ["# CHASING-RES-008-W1 任務 1 驗證執行輸出", "",
           "執行時間（UTC）：以檔案寫入時間為準；本腳本只做離線靜態檢查（Layer 1），"
           "不呼叫任何外部 API。驗證邏輯重用 validate-res007.py 的 "
           "validate_artist_dataset（v3 規則），不複製、不改舊腳本。", ""]

    # 0. 舊版凍結檢查
    raw = V1_PATH.read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    frozen_ok = digest == V1_SHA256
    out.append("## 0. 舊版夾具凍結檢查")
    out.append(f"- fixtures.json SHA-256：{digest}")
    out.append(f"- 預期值（R07-04 §7.1）：{V1_SHA256}")
    out.append(f"- 判定：{'一致，未修改 ✅' if frozen_ok else '不一致 ❌'}")
    out.append("")

    v1 = json.loads(raw.decode("utf-8"))
    v2 = json.loads(V2_PATH.read_text(encoding="utf-8"))

    # 0b. dataset 同一性檢查
    v1_by_id = {c["case_id"]: c for c in v1["cases"]}
    out.append("## 0b. 新版 dataset 同一性檢查（FX-01～FX-14 須與舊版逐字相同）")
    identical, changed = [], []
    for case in v2["cases"]:
        cid = case["case_id"]
        if cid in v1_by_id:
            (identical if case["dataset"] == v1_by_id[cid]["dataset"] else changed).append(cid)
    out.append(f"- 逐字相同：{len(identical)} 案（{', '.join(identical)}）")
    out.append(f"- 有差異：{len(changed)} 案（{', '.join(changed) or '無'}）")
    out.append(f"- 新增案：{', '.join(c['case_id'] for c in v2['cases'] if c['case_id'] not in v1_by_id)}")
    out.append(f"- 判定：{'全部逐字相同 ✅' if not changed else '有差異 ❌'}")
    out.append("")
    identity_ok = not changed

    # 1. 新版夾具（字面比對 verdict＋規則）
    out.append("## 1. 新版身份夾具（prototype/fixtures/fixtures-v2.json，16 案）")
    out.append("比對對象為預期 verdict（PASS／FAIL）與預期觸發規則集合（v3 基礎編號，字面比對）。"
               "預期 FAIL 者為負向測試，實跑 FAIL 即為通過。")
    out.append("")
    lines, m1, t1 = run_cases(v2, literal_rules=True)
    out += lines
    out.append("")
    out.append(f"新版夾具 verdict＋規則一致：{m1}/{t1} 案。")
    out.append("")

    # 2. 舊版回歸（只比 verdict，沿用 RES-007 判讀標準）
    out.append("## 2. 舊版夾具回歸（prototype/fixtures/fixtures.json，14 案，唯讀）")
    out.append("比對對象為預期 verdict（PASS／FAIL）；expected_failed_rules 為 v2 編號，"
               "僅作對照，不作字面比對。")
    out.append("")
    lines, m2, t2 = run_cases(v1, literal_rules=False)
    out += lines
    out.append("")
    out.append(f"舊版夾具 verdict 一致：{m2}/{t2} 案。")
    out.append("")

    total_ok = frozen_ok and identity_ok and m1 == t1 and m2 == t2
    out.append("## 總結")
    out.append(f"- 舊版凍結檢查：{'通過 ✅' if frozen_ok else '失敗 ❌'}")
    out.append(f"- 新版 dataset 同一性：{'通過 ✅' if identity_ok else '失敗 ❌'}")
    out.append(f"- 新版夾具（verdict＋規則）：{m1}/{t1} 案一致")
    out.append(f"- 舊版夾具回歸（verdict）：{m2}/{t2} 案一致")
    out.append(f"- 總判定：{'全部通過 ✅' if total_ok else '有不一致 ❌'}")
    text = "\n".join(out)
    print(text)
    if log_path:
        log_path.write_text(text + "\n", encoding="utf-8")
        print(f"\n[log written to {log_path}]")
    return 0 if total_ok else 1


if __name__ == "__main__":
    sys.exit(main())
