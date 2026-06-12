# SIL Test Report - <모델명>

## 1. 메타데이터

| 필드 | 값 |
|---|---|
| 모델 | <모델명>.slx (`<모델 경로>`) |
| 테스트 모드 | SIL |
| 런 ID | <YYYY-MM-DD_HHMM> |
| MATLAB 버전 | <ver> |
| 생성 코드 | `<코드 경로>` |
| 하네스 | <모델명>_SILHarness.slx |
| 작성 일시 | <YYYY-MM-DD HH:MM> |

## 2. 요약

| 전체 TC | Pass | Fail | 미실행 | 커버 요구사항 |
|---|---|---|---|---|
| <n> | <n> | <n> | <n> | <n> / <전체 수집 n> |

<Fail이 있으면 한 단락으로 핵심 실패 내용 요약.>

## 3. 요구사항 추적성

| ReqID | 문서 | 제목 | 리비전 | 연계 TC | 최신 판정 |
|---|---|---|---|---|---|
| PROJ-1234 | SRS | <제목> | <rev> | TC_..._001, TC_..._002 | Pass |
| PROJ-1236 | SRS | <제목> | <rev> | — (단위 테스트 불가: <사유>) | N/A |

## 4. TestCase 결과

| TC ID | 제목 | ReqID | 판정 | 상세 (실패 시) | 비고 |
|---|---|---|---|---|---|
| TC_..._001 | <제목> | PROJ-1234 | Pass | | |
| TC_..._002 | <제목> | PROJ-1234 | Fail | Out_X: maxErr=0.13 @ t=0.515s (tol 0.01) | 플롯: `04_results/<런>/..._Out_X.png` |

## 5. 실행 이력

| 런 ID | 일시 | 모드 | Pass / Fail / 전체 | 비고 |
|---|---|---|---|---|
| <YYYY-MM-DD_HHMM> | <일시> | SIL | <p>/<f>/<n> | |

## 6. 상세 결과 위치

- 판정 JSON / 신호 MAT / 비교 플롯: `TestArtifacts/<모델명>/04_results/<런 ID>/`
- TC 명세: `TestArtifacts/<모델명>/02_testcases/`
