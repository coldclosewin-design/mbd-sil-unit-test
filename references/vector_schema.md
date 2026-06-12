# 테스트 벡터 파일 스키마 (CSV / Excel)

벡터 파일은 TC 1개당 1개, `03_vectors/TC_<모델명>_<NNN>_vectors.csv` (또는 `.xlsx`).
MATLAB `readtable`로 읽히는 형식이어야 한다.

## 구조

```csv
time,In_VehSpeed,In_LightSwitch,In_BodyState.IgnOn,EXP_Out_LowbeamReq,EXP_Out_DiagStatus
#TYPE,double,uint8,boolean,boolean,uint8
#ABSTOL,0.01,0,0,0,0
#RELTOL,0,0,0,0,0
#PARAM,K_DebounceTime_ms,500,,,
0.000,0,0,0,0,0
0.005,10.5,1,1,0,0
0.010,10.5,1,1,0,0
...
0.500,10.5,1,1,1,0
```

### 행 규칙

| 행 | 의미 |
|---|---|
| 1행 (헤더) | 열 이름. `time` + 입력 열 + `EXP_` 접두사 기대출력 열 |
| `#TYPE` | 열별 데이터 타입: `double`, `single`, `boolean`, `uint8/16/32`, `int8/16/32`, `enum:<EnumType>` |
| `#ABSTOL` | 기대출력 열의 절대 허용오차 (입력 열에서는 무시) |
| `#RELTOL` | 기대출력 열의 상대 허용오차 (입력 열에서는 무시) |
| `#PARAM` | 캘리브레이션 파라미터 오버라이드: 2번째 칸 = 변수명, 3번째 칸 = 값. 여러 개면 `#PARAM` 행 반복 |
| 데이터 행 | 시각별 입력값과 기대출력값 |

### 열 규칙

- `time`: 초 단위, 0부터 시작, **단조 증가**, 모든 값이 모델 `FixedStep`(5ms 또는 10ms)의
  **정수배**여야 한다. 멀티레이트 모델은 기본 레이트(가장 빠른 주기) 격자 사용.
- 입력 열: 이름은 모델 Inport 블록 이름과 **정확히 일치** (`model_interface.json` 기준).
- 버스 입력: leaf 신호를 dot-notation으로 평탄화 — `In_BodyState.IgnOn`.
  중첩 버스는 `In_Bus.Sub.Leaf`. 버스의 **모든 leaf 열이 존재**해야 한다 (누락 시 실행 전 에러).
- 기대출력 열: `EXP_` + Outport 블록 이름 (버스 출력이면 `EXP_Out_Bus.Leaf`).
  모든 Outport를 검증할 필요는 없다 — `EXP_` 열이 있는 출력만 판정 대상.
- 값 표기: boolean은 `0/1`, enum은 정수값 또는 `enum:<타입>` 지정 시 멤버 이름.

## 판정 의미

기대출력 열마다, 모든 데이터 행(샘플)에 대해:

```
|actual - expected| <= ABSTOL + RELTOL * |expected|
```

전 샘플 통과 시 해당 신호 Pass. TC의 verdict는 **모든 `EXP_` 신호가 Pass**일 때 Pass.

- boolean / enum / 정수형: `#ABSTOL=0, #RELTOL=0` (정확 일치)을 기본으로 한다.
- 입력은 zoh(zero-order hold)로 주입된다 — 데이터 행 사이 선형 보간 없음.
  값이 바뀌는 시점은 해당 행의 `time`부터 적용.

## 작성 시 주의 (Phase 2에서 TC 도출할 때)

- 시간 조건 요구사항(디바운스 등)은 천이 전/천이 직후/충분히 경과 후 3개 구간의
  기대값을 모두 포함시킬 것.
- 상태 초기화: 시뮬레이션은 모델 초기 상태에서 시작한다. 특정 선행 상태가 필요하면
  벡터 앞부분에 셋업 구간을 두고, TC .md의 Preconditions에 그 의도를 기술.
- `#PARAM` 변수명은 모델에서 실제 참조하는 변수명(워크스페이스/딕셔너리)과 일치해야 한다.

전체 예시는 [../templates/vector_template.csv](../templates/vector_template.csv) 참조.
