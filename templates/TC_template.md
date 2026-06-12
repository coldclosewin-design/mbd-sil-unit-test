# TC_<모델명>_<NNN>: <짧은 제목>

| 필드 | 값 |
|---|---|
| TC ID | TC_<모델명>_<NNN> |
| 대상 모델 | <모델명>.slx |
| 테스트 레벨 / 모드 | Unit I/O / SIL |
| 요구사항 ID | <POLARION-ID-1>, <POLARION-ID-2> |
| 요구사항 출처 | SRS / SADS / SUDS (ID별로 표기) |
| 요구사항 리비전 | <Phase 1에서 수집한 Polarion 리비전/베이스라인> |
| 커버 관점 | nominal \| boundary \| timing/state |
| 작성자 | <agent + 사용자> |
| Status | Draft <!-- Draft → Approved (Gate A) → Executed (Phase 4) --> |

## 테스트 목적

<1~3문장: 어떤 요구사항 동작을 모델 I/O 경계에서 검증하는지. 요구사항 원문 표현과 연결되게 작성.>

## 사전 조건 (Preconditions)

- 모델 샘플 타임: <5ms|10ms> (인트로스펙션으로 확인됨)
- 초기 입력값 / 초기 상태 가정: <기술. 셋업 구간이 벡터에 포함되면 그 의도를 명시>
- 파라미터 오버라이드: <없음 | #PARAM 목록과 의도>
- SIL 전제조건 검증 통과 (생성 코드 존재, 체크섬 OK)

## 테스트 절차

1. 벡터 파일의 입력 시퀀스를 모델 Inport에 인가한다 (zoh, 보간 없음).
2. SIL 모드로 <T> 초 시뮬레이션한다.
3. 각 `EXP_` 출력을 아래 허용오차로 비교한다.

## 테스트 벡터

- 벡터 파일: `../03_vectors/TC_<모델명>_<NNN>_vectors.csv`
- 길이: <N> 샘플 @ <Ts> ms
- 허용오차: 신호별로 벡터 파일 `#ABSTOL`/`#RELTOL` 메타행에 정의
  (요약: <예: 전 신호 정확 일치, Out_Current만 rel 1%>)

## 기대 결과 (서술)

<사람이 읽는 기대 동작 서술. 요구사항 문구와 추적 가능하게.
예: "IgnOn=1이고 LightSwitch=AUTO에서 조도 임계 미만이 500ms 지속되면 Out_LowbeamReq=1이 된다.">

## 결과 (Result)

| 런 ID | 일시 | 모드 | 판정 | 상세 |
|---|---|---|---|---|
| _pending_ | | SIL | _pending_ | |
