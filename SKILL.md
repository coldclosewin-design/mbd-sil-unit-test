---
name: mbd-sil-unit-test
description: >
  Run SIL (Software-in-the-Loop) unit I/O tests for MATLAB Simulink models
  (.slx) using Simulink Test and already-generated Embedded Coder C code.
  Use this skill when the user asks to test a Simulink model or ASW component
  (e.g. "test ASW_LowbeamController", "run SIL test", "SIL 테스트 실행",
  "테스트케이스 만들어줘", "create test cases for the Lowbeam model",
  "verify the model against SRS requirements", or "generate a test report").
  Covers: fetching SRS/SADS/SUDS requirements from Polarion, drafting test
  case specs (.md) and test vectors (CSV/Excel), building a SIL test harness,
  running tolerance-based pass/fail comparison via MATLAB MCP, and publishing
  a traceability + result report to Confluence.
---

# MBD SIL 단위 테스트 스킬

Simulink 모델(.slx) 단위로 **SIL(Software-in-the-Loop) 입출력 테스트**를 수행하는 스킬이다.
Polarion에서 SRS/SADS/SUDS 요구사항을 읽어 TestCase를 도출하고, 이미 생성된 Embedded Coder
C 코드를 Simulink Test SIL 하네스로 실행하여 허용오차 기반 Pass/Fail을 판정한 뒤,
결과를 로컬 리포트와 Confluence 페이지(모델당 1개)로 정리한다.

> **범위**: 이 스킬은 SIL 전용이다. MIL(모델 시뮬레이션) 테스트는 추후 별도 스킬로 제공된다.
> 산출물(`run_summary.json`의 `mode` 필드 등)은 MIL 확장을 고려해 실행 모드에 중립적으로 설계되어 있다.

## 전제 조건 (시작 전 반드시 확인)

1. **MATLAB MCP** 연결됨. MATLAB R2023a 이상 + Simulink, Simulink Test, Embedded Coder 라이선스.
2. **Polarion MCP** 연결됨 (요구사항 읽기 전용). **Confluence MCP**는 Phase 5에서만 필요.
3. 리포지토리 구조: `<프로젝트>/` = 생성 코드, `<프로젝트>_MBD/` = .slx 모델.
   두 경로가 워크스페이스에서 명확하지 않으면 사용자에게 질문한다.
4. 대상 모델의 **생성 코드가 이미 존재**해야 한다. 이 스킬은 절대 코드를 (재)생성하지 않는다.
   상세 검사 방법: [references/matlab-api-reference.md](references/matlab-api-reference.md)의 "SIL 전제조건" 절.

## 워크플로우: 5 Phase + 2 Gate

전체 흐름: `Phase 0 셋업 → Phase 1 요구사항 → Phase 2 TC 초안 → [Gate A: 사용자 리뷰] →
Phase 3 SIL 실행 → Phase 4 로컬 리포트 → [Gate B: 게시 확인] → Phase 5 Confluence 게시`

### Phase 0 — 셋업 & 모델 인트로스펙션

1. 테스트 대상 모델(.slx)을 `<프로젝트>_MBD/`에서 찾는다. 후보가 여러 개면 사용자에게 확인.
2. 산출물 폴더 `TestArtifacts/<모델명>/`을 생성한다.
   구조와 명명 규칙: [references/folder-structure.md](references/folder-structure.md)
3. **기존 산출물이 이미 있으면** 폴더 내용으로 진행 단계를 판별하고, 처음부터 다시 할지
   이어서 할지(resume) 사용자에게 제안한다 (재진입 규칙은 folder-structure.md 참조).
4. 스킬의 `scripts/*.m`을 `TestArtifacts/_scripts/`로 복사하고 MATLAB 경로에 추가한다.
5. MATLAB MCP로 `introspect_model.m` 실행 → Inport/Outport, 데이터 타입, 버스 leaf 신호,
   샘플 타임(5ms/10ms 예상), 솔버 설정, AUTOSAR/일반 스타일을 수집하여
   `00_setup/model_interface.json`에 저장.
6. `verify_sil_prereqs.m` 실행 → 라이선스/컴파일러/생성 코드 존재 검사.
   **실패 시(특히 모델↔코드 체크섬 불일치): 즉시 중단하고 사용자에게 보고한다. 절대 코드 생성을 시도하지 않는다.**

### Phase 1 — 요구사항 분석 (Polarion, 읽기 전용)

1. 모델명에서 검색 키워드를 도출한다 (예: `ASW_LowbeamController` → "Lowbeam").
   키워드를 사용자에게 확인받는다. 사용자가 워크아이템 ID 목록을 직접 주면 그것을 우선한다.
2. Polarion MCP로 SRS/SADS/SUDS 워크아이템을 검색·수집한다.
   상세 절차: [references/polarion-workflow.md](references/polarion-workflow.md)
3. `01_requirements/requirements_summary.md` 작성
   (템플릿: [templates/requirements_summary_template.md](templates/requirements_summary_template.md)).
   각 요구사항에 대해 "모델 단위 I/O 테스트 가능 여부(Y/N + 사유)"를 판정한다.
4. 요구사항 범위를 사용자에게 간단히 확인받는다 (가벼운 확인 — Gate 아님).

### Phase 2 — TestCase 초안 작성

1. 범위 내 요구사항마다 1개 이상의 TC를 도출한다.
   커버 관점: **nominal(정상), boundary(경계값), timing/state(주기·디바운스·상태 천이)**.
2. TC 명세는 `02_testcases/TC_<모델명>_<NNN>.md`
   (템플릿: [templates/TC_template.md](templates/TC_template.md)).
3. 테스트 벡터는 `03_vectors/TC_<모델명>_<NNN>_vectors.csv`
   (스키마: [references/vector_schema.md](references/vector_schema.md),
   예시: [templates/vector_template.csv](templates/vector_template.csv)).
   - 시간 격자는 반드시 Phase 0에서 확인한 모델 샘플 타임의 배수.
   - 캘리브레이션 파라미터 오버라이드가 필요하면 `#PARAM` 메타행 사용.
4. `02_testcases/traceability_matrix.md` 작성 (ReqID ↔ TC ↔ 벡터 파일).

### Gate A — TC 리뷰 (필수 정지, 생략 불가)

다음을 사용자에게 제시한다:
- TC 목록 요약 (TC ID, 제목, 대상 요구사항, 커버 관점)
- 추적성 매트릭스
- 대표 벡터 파일 미리보기 1~2개

그리고 **명시적으로 질문한다**: "이 TestCase들로 SIL 실행을 승인하시겠습니까?
실행 전에 .md/.csv 파일을 직접 수정하셔도 됩니다."

- 명시적 승인 전에는 절대 Phase 3로 진행하지 않는다.
- 사용자가 파일을 수정했다면 다시 읽어서 벡터↔샘플타임 정합성을 재검증한다.

### Phase 3 — SIL 실행

1. `create_sil_harness.m` 실행 — 기존 하네스가 있으면 재사용, 없으면 외부 저장 방식으로 생성.
   원본 .slx는 절대 수정되지 않는다.
2. TC마다 `run_sil_test.m` 실행: 벡터 로드 → SIL 시뮬레이션 → 허용오차 비교 →
   판정 JSON + 신호 비교 플롯(PNG)을 `04_results/<런타임스탬프>/`에 저장.
3. 모든 MATLAB 스크립트 출력은 `===RESULT_JSON_BEGIN===` / `===RESULT_JSON_END===`
   센티넬 사이의 JSON을 파싱한다.
4. MATLAB 에러 발생 시: [references/matlab-api-reference.md](references/matlab-api-reference.md)의
   "트러블슈팅" 절로 진단한다. 해결 불가능한 실패는 TC를 조용히 건너뛰지 말고 사용자에게 보고한다.
5. 첫 SIL 실행은 SIL 래퍼 컴파일 때문에 느릴 수 있음을 사용자에게 미리 알린다.

### Phase 4 — 로컬 리포트

1. `export_results.m`로 TC별 판정을 집계 → `04_results/<런>/run_summary.json`.
2. `05_reports/<모델명>_SIL_report_<날짜>.md` 작성
   (템플릿: [templates/report_template.md](templates/report_template.md)).
3. 각 TC .md의 Result 표에 런 ID/날짜/판정을 추가한다 (Status를 `Executed`로 갱신).

### Gate B — 외부 게시 전 확인

로컬 리포트 요약(전체/Pass/Fail 수, Fail TC 목록)을 보여주고,
Confluence에 게시할지 사용자에게 확인받는다. 동의 전에는 외부에 아무것도 쓰지 않는다.

### Phase 5 — Confluence 게시

모델당 1개 페이지를 생성 또는 갱신한다.
페이지 구성·생성/갱신 판단·실행 이력 누적 규칙:
[references/confluence-report-format.md](references/confluence-report-format.md)

- 스페이스 키와 부모 페이지는 최초 1회 사용자에게 질문하고 `00_setup/config.json`에 저장,
  이후 실행에서는 저장값을 재사용한다.

## 절대 규칙

1. **Polarion에 쓰기 금지** — 요구사항은 읽기만 한다.
2. **코드 (재)생성 금지** — 체크섬 불일치 등 어떤 상황에서도 코드를 빌드/재생성하지 않는다.
   중단하고 사용자에게 보고한다.
3. **Gate A 생략 금지** — 사용자 승인 없이 SIL을 실행하지 않는다.
4. **원본 .slx 수정 금지** — 하네스는 항상 외부 저장(`SaveExternally`),
   작업 디렉터리는 `<프로젝트>_MBD/` 밖에서.
5. MATLAB 실행은 가능한 한 `scripts/`의 함수를 인자만 바꿔 호출한다.
   스크립트로 표현 불가능한 경우에만 임시 코드를 작성한다.
6. 기존 산출물이 있는 모델은 무조건 덮어쓰지 말고 재진입(resume)을 먼저 제안한다.

## 실사용 검증 가이드 (스킬 도입 시 1회)

이 스킬을 새 리포지토리에 처음 적용할 때는 전체 자동 실행 전에 드라이런을 권장한다:

1. 대표 모델 1개(예: `ASW_LowbeamController`)로 Phase 0 → Gate A까지만 진행.
2. `model_interface.json`이 실제 모델 인터페이스와 일치하는지 수동 확인.
3. AUTOSAR 타겟(`autosar.tlc`) 모델은 SIL 하네스 생성이 실패할 수 있다 —
   이 경우 matlab-api-reference.md의 AUTOSAR 폴백 절차를 따르고,
   실모델에서 확인된 차이점을 해당 문서에 보강한다.
4. 문제없으면 Phase 3 이후를 진행하고, 이후 모델부터는 전체 워크플로우를 사용한다.
