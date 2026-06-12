# mbd-sil-unit-test

MATLAB Simulink 코드 생성 컴포넌트(예: `ASW_LowbeamController.slx`)를 **모델 파일 단위로
SIL(Software-in-the-Loop) 테스트**하는 GitHub Copilot Agent Skill.

Polarion에서 SRS/SADS/SUDS 요구사항을 읽어 TestCase를 도출하고, 이미 생성된 Embedded Coder
C 코드를 Simulink Test SIL 하네스로 실행하여 허용오차 기반 Pass/Fail을 판정한 뒤, 결과를
로컬 리포트와 Confluence 페이지(모델당 1개)로 정리한다.

## 요구 환경

- VSCode + GitHub Copilot (Agent Skills 지원 버전)
- MATLAB R2023a+ / Simulink / Simulink Test / Embedded Coder
- MCP 서버: **MATLAB MCP**, **Polarion MCP** (읽기 전용), **Confluence MCP** (리포트 게시용)
- 리포지토리 구조: `<프로젝트>/` = 생성 코드, `<프로젝트>_MBD/` = .slx 모델

## 설치

테스트 대상 리포지토리의 `.github/skills/` 아래로 이 리포를 복사한다:

```
<대상 리포>/.github/skills/mbd-sil-unit-test/
├── SKILL.md
├── references/
├── templates/
└── scripts/
```

이후 Copilot에게 "test ASW_LowbeamController", "SIL 테스트 실행", "테스트케이스 만들어줘"
등으로 요청하면 스킬이 자동으로 트리거된다.

## 워크플로우 요약

```
Phase 0 셋업/모델 인트로스펙션
  → Phase 1 Polarion 요구사항 분석
  → Phase 2 TC 초안 (.md 명세 + CSV 벡터)
  → [Gate A: 사용자 TC 리뷰·승인 — 필수]
  → Phase 3 SIL 실행 (Simulink Test 하네스)
  → Phase 4 로컬 리포트
  → [Gate B: 게시 확인]
  → Phase 5 Confluence 게시 (모델당 1페이지)
```

핵심 정책: 코드 재생성 금지(체크섬 불일치 시 중단·보고) / Polarion 쓰기 금지 /
원본 .slx 비수정(하네스 외부 저장) / Gate A 생략 금지.

상세 워크플로우는 [SKILL.md](SKILL.md), API 함정·트러블슈팅은
[references/matlab-api-reference.md](references/matlab-api-reference.md) 참조.

## 로드맵

- MIL(모델 시뮬레이션) 스킬 별도 제작 예정 — 본 스킬의 `compare_tolerance.m`을 판정 권위로
  재사용하고, MIL↔SIL Back-to-Back은 Test Manager equivalence 경로로 확장
  (references/matlab-api-reference.md §6 참조).
