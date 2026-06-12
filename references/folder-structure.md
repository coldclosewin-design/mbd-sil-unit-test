# 산출물 폴더 구조 및 명명 규칙

## 위치

`TestArtifacts/`는 `<프로젝트>/`(생성 코드)와 `<프로젝트>_MBD/`(모델)의 **형제 폴더**로 생성한다.
사용자가 다른 위치를 지정하면 그 경로를 `00_setup/config.json`의 `artifactsRoot`에 기록하고 따른다.

## 표준 구조 (모델당 1개 서브트리)

```
TestArtifacts/
├── _scripts/                            # 스킬의 scripts/*.m 복사본 (MATLAB 경로에 추가)
└── <모델명>/                            # 예: ASW_LowbeamController
    ├── 00_setup/
    │   ├── model_interface.json         # Phase 0 인트로스펙션 결과
    │   └── config.json                  # 경로/Confluence/Polarion 설정 (아래 스키마)
    ├── 01_requirements/
    │   └── requirements_summary.md      # Phase 1 결과
    ├── 02_testcases/
    │   ├── TC_<모델명>_001.md
    │   ├── TC_<모델명>_002.md
    │   └── traceability_matrix.md
    ├── 03_vectors/
    │   └── TC_<모델명>_001_vectors.csv  # .xlsx도 허용
    ├── 04_results/
    │   └── <YYYY-MM-DD_HHMM>/           # 런 1회당 폴더 1개. 폴더명 = 런 ID
    │       ├── TC_<모델명>_001_verdict.json
    │       ├── TC_<모델명>_001_signals.mat
    │       ├── TC_<모델명>_001_<신호명>.png
    │       └── run_summary.json
    ├── 05_reports/
    │   └── <모델명>_SIL_report_<YYYY-MM-DD>.md
    └── harness/
        └── <모델명>_SILHarness.slx      # 외부 저장 하네스 (원본 모델 비수정)
```

## 명명 규칙

| 항목 | 규칙 | 예 |
|---|---|---|
| TC ID | `TC_<모델명>_<NNN>` (NNN: 001부터 3자리) | `TC_ASW_LowbeamController_001` |
| 벡터 파일 | `<TC ID>_vectors.csv` (또는 `.xlsx`) | `TC_ASW_LowbeamController_001_vectors.csv` |
| 런 ID | `YYYY-MM-DD_HHMM` (로컬 시각) | `2026-06-12_1430` |
| 하네스 | `<모델명>_SILHarness` | `ASW_LowbeamController_SILHarness` |
| 리포트 | `<모델명>_SIL_report_<YYYY-MM-DD>.md` | — |

## config.json 스키마

```json
{
  "modelName": "ASW_LowbeamController",
  "modelPath": "C:/.../<프로젝트>_MBD/ASW_LowbeamController.slx",
  "codeGenFolder": "C:/.../<프로젝트>/<생성코드 폴더>",
  "artifactsRoot": "C:/.../TestArtifacts",
  "polarionKeyword": "Lowbeam",
  "confluence": {
    "spaceKey": "",
    "parentPageId": "",
    "pageId": ""
  }
}
```

- `confluence.pageId`는 Phase 5에서 페이지 최초 생성 후 기록 → 다음 실행부터 갱신 대상 식별에 사용.
- 빈 문자열은 "아직 미설정"을 의미하며, 해당 시점에 사용자에게 질문한다.

## 재진입(resume) 감지 규칙

`TestArtifacts/<모델명>/`이 이미 존재하면 아래 표로 완료 단계를 판별하고,
"이어서 진행 / 특정 Phase부터 재실행 / 전체 초기화" 중 하나를 사용자에게 제안한다.

| 존재하는 파일 | 완료된 단계 |
|---|---|
| `00_setup/model_interface.json` | Phase 0 완료 |
| `01_requirements/requirements_summary.md` | Phase 1 완료 |
| `02_testcases/TC_*.md` + `traceability_matrix.md` + `03_vectors/*` | Phase 2 완료 (Gate A는 별도 — TC .md의 Status 필드 확인) |
| TC .md의 `Status: Approved` | Gate A 통과 |
| `04_results/<런>/run_summary.json` | Phase 3~4 완료 (해당 런) |
| TC .md의 `Status: Executed` + Result 표에 런 기록 | Phase 4 완료 |
| `config.json`의 `confluence.pageId` 비어있지 않음 | Phase 5 경험 있음 (페이지 갱신 모드) |

주의:
- 재실행 시 `04_results/`의 기존 런 폴더는 절대 삭제/덮어쓰지 않는다 — 항상 새 런 ID 폴더를 만든다.
- TC를 수정/추가했다면 Gate A를 다시 거친다 (Status를 `Draft`로 되돌림).
- "전체 초기화"를 선택해도 `04_results/`(과거 실행 이력)는 삭제하지 말고 사용자에게 별도 확인을 받는다.
